package com.example.cal_counter

import android.app.AlarmManager
import android.app.PendingIntent
import android.app.WallpaperColors
import android.app.WallpaperManager
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Typeface
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import android.util.DisplayMetrics
import android.util.SizeF
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Widget «Balance del día» de la pantalla de inicio: los cuatro anillos de
 * Calorías (calorías, proteínas, grasas y carbohidratos de hoy frente al
 * objetivo). Tocarlo abre la app; mantenerlo pulsado → Ajustes abre
 * [WidgetConfigActivity] (colores, modo y transparencia de cada widget).
 *
 * La app le envía los datos por el canal [BalanceWidget.CANAL] cada vez que
 * cambian (`balanceWidgetSyncProvider`); aquí se guardan y se dibujan. Si los
 * datos son de otro día (pasó la medianoche sin abrir la app), muestra el día
 * vacío con los objetivos: una alarma lo redibuja poco después de medianoche.
 *
 * Forma y diseño según el tamaño, como los widgets de Google: cuatro
 * columnas con textos, una píldora con los anillos en fila (bajo y ancho),
 * una «galleta» con los anillos concéntricos (cuadrado) o una píldora con las
 * kcal (bajo y estrecho). En Android 12+ va un diseño por orientación y el
 * lanzador cambia solo al estirarlo.
 */
class BalanceWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        BalanceWidget.actualizar(context, manager, ids)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        opciones: Bundle,
    ) {
        BalanceWidget.actualizar(context, manager, intArrayOf(id))
    }

    override fun onDeleted(context: Context, ids: IntArray) {
        BalanceWidget.borrarEstilos(context, ids)
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            BalanceWidget.ACCION_MEDIANOCHE,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED -> BalanceWidget.actualizarTodos(context)
            else -> super.onReceive(context, intent)
        }
    }

    override fun onDisabled(context: Context) {
        BalanceWidget.cancelarMedianoche(context)
    }
}

/** Estilo de un widget colocado; lo elige su pantalla de ajustes. */
data class WidgetEstilo(
    /** Colores del sistema (Material You, Android 12+) en vez de los de la app. */
    val coloresSistema: Boolean = false,
    val modo: Modo = Modo.AUTOMATICO,
    /** 1 = fondo opaco; 0 = sin fondo. */
    val opacidad: Float = 1f,
) {
    enum class Modo { AUTOMATICO, CLARO, OSCURO }
}

object BalanceWidget {
    /** Canal de la app (`AndroidHomeScreenWidget`). */
    const val CANAL = "cal_counter/widget"
    const val ACCION_MEDIANOCHE = "com.example.cal_counter.widget.MEDIANOCHE"

    private const val PREFERENCIAS = "widget_balance"
    private const val FECHA = "fecha"

    /** Por debajo de esta opacidad, el texto va sobre el fondo de pantalla. */
    const val OPACIDAD_SOBRE_FONDO = 0.5f

    /** Tamaños (dp) que separan los diseños. */
    private const val ANCHO_FILA = 200f
    private const val ALTO_COLUMNAS = 100f

    /** Hueco del widget si el lanzador no lo dice (el de widget_balance_info). */
    private const val ANCHO_DP = 250f
    private const val ALTO_DP = 110f

    /** Lado mayor de las imágenes de los diseños pequeños (memoria de RemoteViews). */
    private const val IMAGEN_MAX_PX = 640f
    private const val ANILLO_MAX_PX = 288

    /** Márgenes de widget_balance.xml. */
    private const val MARGEN_LADO_DP = 6f
    private const val MARGEN_ARRIBA_DP = 10f
    private const val MARGEN_ABAJO_DP = 8f
    private const val MARGEN_COLUMNA_DP = 4f
    private const val MARGEN_NOMBRE_DP = 4f

    /** Tamaños del texto de las columnas y el mínimo al encogerlo. */
    private const val NOMBRE_SP = 12f
    private const val VALOR_SP = 11f
    private const val MINIMO_SP = 7f

    /** Los textos no ocupan más de esta parte del alto: el resto, los anillos. */
    private const val PARTE_TEXTOS = 0.5f
    private const val INTERLINEADO = 1.2f

    private class Anillo(
        /** Clave del mensaje y de las preferencias (`BalanceWidgetData`). */
        val clave: String,
        val nombre: String,
        /** Unidad de los textos de la columna (las kcal no la repiten). */
        val unidadColumna: String,
        val unidad: String,
        val columna: Int,
        val anillo: Int,
        val nombreVista: Int,
        val valor: Int,
        val resto: Int,
    )

    // En el orden de `coloresClaros`/`coloresOscuros`.
    private val ANILLOS = listOf(
        Anillo(
            "kcal", "Calorías", "", "kcal",
            R.id.columna_kcal, R.id.anillo_kcal, R.id.nombre_kcal,
            R.id.valor_kcal, R.id.resto_kcal,
        ),
        Anillo(
            "proteinas", "Proteínas", " g", "g",
            R.id.columna_proteinas, R.id.anillo_proteinas, R.id.nombre_proteinas,
            R.id.valor_proteinas, R.id.resto_proteinas,
        ),
        Anillo(
            "grasas", "Grasas", " g", "g",
            R.id.columna_grasas, R.id.anillo_grasas, R.id.nombre_grasas,
            R.id.valor_grasas, R.id.resto_grasas,
        ),
        Anillo(
            "carbohidratos", "Carbohidratos", " g", "g",
            R.id.columna_carbohidratos, R.id.anillo_carbohidratos,
            R.id.nombre_carbohidratos, R.id.valor_carbohidratos, R.id.resto_carbohidratos,
        ),
    )

    /** La versión clara y la oscura; la misma si no la elige el lanzador. */
    private class Tintas(val clara: Tinta, val oscura: Tinta) {
        val fija get() = clara === oscura
    }

    /** Lo que se dibuja en una actualización, sea cual sea el tamaño. */
    private class Dibujo(val balance: Balance, val tintas: Tintas, val opacidad: Float)

    /** Guarda los datos que envía la app (`BalanceWidgetData.toMap`). */
    fun guardar(context: Context, datos: Map<*, *>) {
        val e = preferencias(context).edit()
        e.putString(FECHA, datos[FECHA] as? String ?: "")
        for (a in ANILLOS) {
            e.putFloat(a.clave, numero(datos[a.clave]))
            e.putFloat(a.clave + "Objetivo", numero(datos[a.clave + "Objetivo"]))
        }
        colores(datos["coloresClaros"]).forEachIndexed { i, c -> e.putInt("claro$i", c) }
        colores(datos["coloresOscuros"]).forEachIndexed { i, c -> e.putInt("oscuro$i", c) }
        e.apply()
    }

    fun estilo(context: Context, id: Int): WidgetEstilo {
        val p = preferencias(context)
        return WidgetEstilo(
            coloresSistema = p.getBoolean("estilo${id}_sistema", false),
            modo = WidgetEstilo.Modo.entries.getOrElse(p.getInt("estilo${id}_modo", 0)) {
                WidgetEstilo.Modo.AUTOMATICO
            },
            opacidad = p.getFloat("estilo${id}_opacidad", 1f),
        )
    }

    fun guardarEstilo(context: Context, id: Int, estilo: WidgetEstilo) {
        preferencias(context).edit()
            .putBoolean("estilo${id}_sistema", estilo.coloresSistema)
            .putInt("estilo${id}_modo", estilo.modo.ordinal)
            .putFloat("estilo${id}_opacidad", estilo.opacidad)
            .apply()
    }

    fun borrarEstilos(context: Context, ids: IntArray) {
        val e = preferencias(context).edit()
        for (id in ids) {
            for (sufijo in listOf("sistema", "modo", "opacidad")) e.remove("estilo${id}_$sufijo")
        }
        e.apply()
    }

    /** Redibuja todos los widgets colocados (ninguno: nada que hacer). */
    fun actualizarTodos(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(
            ComponentName(context, BalanceWidgetProvider::class.java),
        )
        if (ids.isNotEmpty()) actualizar(context, manager, ids)
    }

    /** Cada widget con su estilo y su tamaño. */
    fun actualizar(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) {
            val dibujo = dibujo(context, estilo(context, id))
            val tamanos = tamanos(manager.getAppWidgetOptions(id))
            val views = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && tamanos.size > 1) {
                RemoteViews(tamanos.associateWith { vista(context, dibujo, it, conClic = true) })
            } else {
                vista(context, dibujo, tamanos.first(), conClic = true)
            }
            manager.updateAppWidget(id, views)
        }
        programarMedianoche(context)
    }

    /** El widget con [estilo] a [tamano] (dp), sin abrir la app al tocarlo: la vista previa de los ajustes. */
    fun vistaPrevia(context: Context, estilo: WidgetEstilo, tamano: SizeF): RemoteViews =
        vista(context, dibujo(context, estilo), tamano, conClic = false)

    /** Tamaños del widget (dp): el de cada orientación en Android 12+; antes, el de vertical. */
    fun tamanos(opciones: Bundle): List<SizeF> {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val lista = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                opciones.getParcelableArrayList(AppWidgetManager.OPTION_APPWIDGET_SIZES, SizeF::class.java)
            } else {
                @Suppress("DEPRECATION")
                opciones.getParcelableArrayList(AppWidgetManager.OPTION_APPWIDGET_SIZES)
            }
            if (!lista.isNullOrEmpty()) return lista.distinct()
        }
        val ancho = opciones.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
        val alto = opciones.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
        return listOf(
            SizeF(
                if (ancho > 0) ancho.toFloat() else ANCHO_DP,
                if (alto > 0) alto.toFloat() else ALTO_DP,
            ),
        )
    }

    private fun vista(context: Context, d: Dibujo, tamano: SizeF, conClic: Boolean): RemoteViews {
        val views = if (tamano.width >= ANCHO_FILA && tamano.height >= ALTO_COLUMNAS) {
            columnas(context, d, tamano)
        } else {
            imagen(context, d, tamano)
        }
        if (conClic) views.setOnClickPendingIntent(android.R.id.background, abrirApp(context))
        return views
    }

    /** Diseños pequeños: forma, anillos y textos en una sola imagen. */
    private fun imagen(context: Context, d: Dibujo, tamano: SizeF): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_balance_imagen)
        val escala = min(context.resources.displayMetrics.density, IMAGEN_MAX_PX / max(tamano.width, tamano.height))
        val w = max(1, (tamano.width * escala).roundToInt())
        val h = max(1, (tamano.height * escala).roundToInt())
        val b = d.balance
        val pintar: (Tinta) -> Bitmap = when {
            tamano.width >= ANCHO_FILA -> { t -> WidgetPintor.fila(w, h, b, t) }
            tamano.height >= ALTO_COLUMNAS -> { t -> WidgetPintor.compacto(w, h, b, t) }
            else -> { t -> WidgetPintor.estrecho(w, h, b, t) }
        }
        imagen(views, R.id.imagen, d.tintas, pintar)
        if (b.conDatos) {
            views.setContentDescription(R.id.imagen, ANILLOS.indices.joinToString(" ") { descripcion(b, it) })
        }
        return views
    }

    /** Cuatro columnas: anillo, nombre, consumido / objetivo y lo que queda. */
    private fun columnas(context: Context, d: Dibujo, tamano: SizeF): RemoteViews {
        val tintas = d.tintas
        val views = RemoteViews(
            context.packageName,
            if (tintas.fija && tintas.clara.sombra) R.layout.widget_balance_sombra else R.layout.widget_balance,
        )
        if (d.opacidad <= 0f) {
            views.setViewVisibility(R.id.fondo, View.GONE)
        } else {
            if (d.opacidad < 1f) views.setInt(R.id.fondo, "setImageAlpha", (d.opacidad * 255).roundToInt())
            color(views, R.id.fondo, "setColorFilter", tintas) { it.fondo }
        }

        // Hueco de cada columna y de los textos.
        val m = context.resources.displayMetrics
        val anchoColumna = px((tamano.width - 2 * MARGEN_LADO_DP) / ANILLOS.size - MARGEN_COLUMNA_DP, m)
        val altoContenido = px(tamano.height - MARGEN_ARRIBA_DP - MARGEN_ABAJO_DP, m)
        val altoTextos = altoContenido * PARTE_TEXTOS - px(MARGEN_NOMBRE_DP, m)

        val b = d.balance
        // Sin datos (la app aún no se ha abierto) quedan los del diseño.
        val valores = ANILLOS.mapIndexed { i, a ->
            if (b.conDatos) "${entero(b.consumidos[i])} / ${entero(b.objetivos[i])}${a.unidadColumna}"
            else context.getString(R.string.widget_sin_dato)
        }
        val restos = ANILLOS.mapIndexed { i, a -> if (b.conDatos) resto(b, i) + a.unidadColumna else "" }

        // El mismo tamaño en las cuatro columnas: el que quepa en todas.
        var nombrePx = tamanoQueCabe(ANILLOS.map { it.nombre }, NOMBRE_SP, true, anchoColumna, m)
        var valorPx = tamanoQueCabe(valores + restos, VALOR_SP, false, anchoColumna, m)
        val altura = (nombrePx + 2 * valorPx) * INTERLINEADO
        if (altura > altoTextos) {
            val minimo = sp(MINIMO_SP, m)
            nombrePx = max(minimo, nombrePx * altoTextos / altura)
            valorPx = max(minimo, valorPx * altoTextos / altura)
        }
        val lado = min(
            ANILLO_MAX_PX,
            min(anchoColumna, altoContenido - (nombrePx + 2 * valorPx) * INTERLINEADO - px(MARGEN_NOMBRE_DP, m))
                .roundToInt().coerceAtLeast(1),
        )

        ANILLOS.forEachIndexed { i, a ->
            views.setTextViewTextSize(a.nombreVista, TypedValue.COMPLEX_UNIT_PX, nombrePx)
            views.setTextViewTextSize(a.valor, TypedValue.COMPLEX_UNIT_PX, valorPx)
            views.setTextViewTextSize(a.resto, TypedValue.COMPLEX_UNIT_PX, valorPx)
            views.setTextViewText(a.valor, valores[i])
            views.setTextViewText(a.resto, restos[i])
            val exceso = b.conDatos && b.restante(i) < 0
            color(views, a.nombreVista, "setTextColor", tintas) { it.texto }
            color(views, a.valor, "setTextColor", tintas) { it.texto }
            color(views, a.resto, "setTextColor", tintas) { if (exceso) it.exceso else it.suave }
            if (b.conDatos) {
                views.setContentDescription(a.columna, descripcion(b, i))
                imagen(views, a.anillo, tintas) { WidgetPintor.anilloSuelto(lado, b, i, it) }
            }
        }
        return views
    }

    /** Un color de cada versión: fijo, o el lanzador lo elige con el modo del sistema. */
    private fun color(views: RemoteViews, id: Int, metodo: String, t: Tintas, elegir: (Tinta) -> Int) {
        if (!t.fija && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            views.setColorInt(id, metodo, elegir(t.clara), elegir(t.oscura))
        } else {
            views.setInt(id, metodo, elegir(t.clara))
        }
    }

    private fun imagen(views: RemoteViews, id: Int, t: Tintas, pintar: (Tinta) -> Bitmap) {
        if (!t.fija && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            views.setIcon(
                id,
                "setImageIcon",
                Icon.createWithBitmap(pintar(t.clara)),
                Icon.createWithBitmap(pintar(t.oscura)),
            )
        } else {
            views.setImageViewBitmap(id, pintar(t.clara))
        }
    }

    private fun resto(b: Balance, i: Int): String {
        val r = b.restante(i)
        return if (r < 0) "Exceso: ${entero(-r)}" else "Quedan ${entero(r)}"
    }

    private fun descripcion(b: Balance, i: Int): String {
        val a = ANILLOS[i]
        return "${a.nombre}: ${entero(b.consumidos[i])} de ${entero(b.objetivos[i])} ${a.unidad}. " +
            "${resto(b, i)} ${a.unidad}."
    }

    private fun dibujo(context: Context, estilo: WidgetEstilo): Dibujo {
        val p = preferencias(context)
        val deHoy = p.getString(FECHA, null) == fechaDeHoy()
        val balance = Balance(
            conDatos = p.contains(FECHA),
            consumidos = ANILLOS.map { if (deHoy) p.getFloat(it.clave, 0f).toDouble() else 0.0 },
            objetivos = ANILLOS.map { p.getFloat(it.clave + "Objetivo", 0f).toDouble() },
        )
        return Dibujo(balance, tintas(context, estilo), estilo.opacidad)
    }

    /**
     * Casi sin fondo, la versión la decide el fondo de pantalla (texto claro
     * con sombra u oscuro). Con fondo, la del modo elegido; en automático,
     * en Android 12+ el lanzador elige la clara o la oscura y antes se usa
     * la del modo del momento.
     */
    private fun tintas(context: Context, estilo: WidgetEstilo): Tintas {
        val sistema = estilo.coloresSistema && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S
        val p = preferencias(context)
        val gris = context.getColor(R.color.widget_texto_suave)
        fun tinta(noche: Boolean, sobreFondo: Boolean): Tinta {
            val c = contextoDeModo(context, noche)
            val anillos = if (sistema) {
                coloresSistema(c)
            } else {
                List(ANILLOS.size) { p.getInt(if (noche) "oscuro$it" else "claro$it", gris) }
            }
            return Tinta(
                texto = c.getColor(if (sistema) R.color.widget_texto_sistema else R.color.widget_texto),
                suave = c.getColor(
                    if (sistema) R.color.widget_texto_suave_sistema else R.color.widget_texto_suave,
                ),
                exceso = c.getColor(R.color.widget_exceso),
                fondo = c.getColor(if (sistema) R.color.widget_fondo_sistema else R.color.widget_fondo),
                opacidad = estilo.opacidad,
                alfaPista = if (sobreFondo) 0.3f else 0.14f,
                sombra = sobreFondo && noche,
                anillos = anillos,
            )
        }

        val noche = when {
            estilo.opacidad < OPACIDAD_SOBRE_FONDO -> !fondoDePantallaClaro(context)
            estilo.modo == WidgetEstilo.Modo.CLARO -> false
            estilo.modo == WidgetEstilo.Modo.OSCURO -> true
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> null
            else -> esNoche(context)
        }
        if (noche == null) return Tintas(tinta(false, false), tinta(true, false))
        val t = tinta(noche, estilo.opacidad < OPACIDAD_SOBRE_FONDO)
        return Tintas(t, t)
    }

    /**
     * Anillos con los colores del sistema (los del fondo de pantalla, en el
     * modo de [c]): tres acentos y el principal girado hacia un tono vecino.
     */
    private fun coloresSistema(c: Context): List<Int> {
        val principal = c.getColor(R.color.widget_anillo1_sistema)
        val hsv = FloatArray(3)
        Color.colorToHSV(principal, hsv)
        hsv[0] = (hsv[0] + 320f) % 360f
        return listOf(
            principal,
            c.getColor(R.color.widget_anillo2_sistema),
            c.getColor(R.color.widget_anillo3_sistema),
            Color.HSVToColor(hsv),
        )
    }

    /**
     * ¿Admite el fondo de pantalla texto oscuro? Si no se puede saber
     * (Android 8.0 o anterior, o un fondo animado sin colores), no: texto
     * claro con sombra, que se lee sobre casi cualquiera.
     */
    private fun fondoDePantallaClaro(context: Context): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O_MR1) return false
        val colores = try {
            WallpaperManager.getInstance(context).getWallpaperColors(WallpaperManager.FLAG_SYSTEM)
        } catch (e: Exception) {
            null
        } ?: return false
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            colores.colorHints and WallpaperColors.HINT_SUPPORTS_DARK_TEXT != 0
        } else {
            colores.primaryColor.luminance() > 0.5f
        }
    }

    /** Tamaño en px de [textos]: [deseadoSp], o menos si alguno no cabe en [ancho]. */
    private fun tamanoQueCabe(
        textos: List<String>,
        deseadoSp: Float,
        negrita: Boolean,
        ancho: Float,
        m: DisplayMetrics,
    ): Float {
        val letra = Paint().apply {
            typeface = if (negrita) Typeface.create("sans-serif-medium", Typeface.NORMAL) else Typeface.DEFAULT
            textSize = sp(deseadoSp, m)
        }
        val mayor = textos.maxOf { letra.measureText(it) }
        return if (mayor <= ancho) letra.textSize else max(sp(MINIMO_SP, m), letra.textSize * ancho / mayor)
    }

    private fun programarMedianoche(context: Context) {
        val alarmas = context.getSystemService(AlarmManager::class.java) ?: return
        val manana = Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, 1)
            set(Calendar.HOUR_OF_DAY, 0)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 5)
            set(Calendar.MILLISECOND, 0)
        }
        // Inexacta y sin despertar el móvil: basta con que esté al día cuando
        // se mire la pantalla. Reemplaza la anterior (mismo PendingIntent).
        alarmas.set(AlarmManager.RTC, manana.timeInMillis, medianoche(context))
    }

    fun cancelarMedianoche(context: Context) {
        context.getSystemService(AlarmManager::class.java)?.cancel(medianoche(context))
    }

    private fun medianoche(context: Context): PendingIntent = PendingIntent.getBroadcast(
        context,
        0,
        Intent(context, BalanceWidgetProvider::class.java).setAction(ACCION_MEDIANOCHE),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    /** Abre la app como el icono del lanzador (recupera la tarea abierta). */
    private fun abrirApp(context: Context): PendingIntent {
        val intent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: Intent(context, MainActivity::class.java)
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        return PendingIntent.getActivity(
            context,
            0,
            intent,
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
        )
    }

    private fun preferencias(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFERENCIAS, Context.MODE_PRIVATE)

    private fun fechaDeHoy(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    private fun esNoche(context: Context): Boolean =
        (context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
            Configuration.UI_MODE_NIGHT_YES

    /** Contexto con el modo claro u oscuro pedido (para leer sus colores). */
    private fun contextoDeModo(context: Context, noche: Boolean): Context {
        val config = Configuration(context.resources.configuration)
        config.uiMode = (config.uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or
            (if (noche) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO)
        return context.createConfigurationContext(config)
    }

    fun px(dp: Float, m: DisplayMetrics): Float =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, dp, m)

    /** Respeta el tamaño de letra del sistema (también el no lineal de Android 14). */
    private fun sp(sp: Float, m: DisplayMetrics): Float =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, sp, m)

    private fun numero(v: Any?): Float = (v as? Number)?.toFloat() ?: 0f

    // Los ARGB opacos superan 2^31 y llegan como Long: toInt() da el mismo color.
    private fun colores(v: Any?): List<Int> =
        (v as? List<*>)?.mapNotNull { (it as? Number)?.toInt() } ?: emptyList()
}
