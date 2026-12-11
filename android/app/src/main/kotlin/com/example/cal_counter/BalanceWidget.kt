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
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import android.util.DisplayMetrics
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import androidx.annotation.RequiresApi
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.roundToLong

/**
 * Widget «Balance del día» de la pantalla de inicio: los cuatro anillos de
 * Calorías (calorías, proteínas, grasas y carbohidratos de hoy frente al
 * objetivo). Tocarlo abre la app.
 *
 * La app le envía los datos por el canal [BalanceWidget.CANAL] cada vez que
 * cambian (`balanceWidgetSyncProvider`); aquí se guardan y se dibujan. Si los
 * datos son de otro día (pasó la medianoche sin abrir la app), muestra el día
 * vacío con los objetivos: una alarma lo redibuja poco después de medianoche.
 *
 * Estilo (`WidgetStyle`, Ajustes → Apariencia): opacidad del fondo, colores
 * de la paleta de la app o del sistema (Material You, Android 12+), forma de
 * las esquinas, tamaño del texto y grosor de los anillos. Sin fondo, el texto
 * es claro (con sombra) u oscuro según el fondo de pantalla al dibujarlo.
 */
class BalanceWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        BalanceWidget.actualizar(context, manager, ids)
    }

    /** Al cambiar de tamaño: los textos se ajustan al nuevo hueco. */
    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        opciones: Bundle,
    ) {
        BalanceWidget.actualizar(context, manager, intArrayOf(id))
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

object BalanceWidget {
    /** Canal de la app (`AndroidHomeScreenWidget`). */
    const val CANAL = "cal_counter/widget"
    const val ACCION_MEDIANOCHE = "com.example.cal_counter.widget.MEDIANOCHE"

    private const val PREFERENCIAS = "widget_balance"
    private const val FECHA = "fecha"

    // Estilo (`WidgetStyle.toMap`), con los valores por defecto de la app.
    private const val OPACIDAD = "opacidadFondo"
    private const val COLORES = "colores"
    private const val FORMA = "forma"
    private const val ESCALA_TEXTO = "escalaTexto"
    private const val GROSOR = "grosor"
    private const val GROSOR_NORMAL = 0.09f

    private val FONDOS = mapOf(
        "recta" to R.drawable.widget_fondo_recta,
        "redonda" to R.drawable.widget_fondo_redonda,
        "pildora" to R.drawable.widget_fondo_pildora,
    )

    /** Lado de los anillos dibujados; el diseño los encaja en su hueco. */
    private const val LADO_DP = 96
    private const val LADO_MAX_PX = 288

    /** Hueco del widget si el lanzador no lo dice (el de widget_balance_info). */
    private const val ANCHO_DP = 250
    private const val ALTO_DP = 110

    /** Márgenes del contenido (los de widget_balance.xml) y de cada columna. */
    private const val MARGEN_LADO_DP = 6f
    private const val MARGEN_ARRIBA_DP = 10f
    private const val MARGEN_ABAJO_DP = 8f
    private const val MARGEN_COLUMNA_DP = 4f
    private const val MARGEN_NOMBRE_DP = 4f

    /** Tamaños del texto con escala 1 y el mínimo al encogerlo. */
    private const val NOMBRE_SP = 12f
    private const val VALOR_SP = 11f
    private const val MINIMO_SP = 7f

    /** Los textos no ocupan más de esta parte del alto: el resto, los anillos. */
    private const val PARTE_TEXTOS = 0.5f
    private const val INTERLINEADO = 1.2f

    /** Tinta de los textos y del anillo pintado. */
    private class Tinta(
        val texto: Int,
        val suave: Int,
        val exceso: Int,
        val alfaPista: Float,
        val sombra: Boolean,
    )

    /** Sin fondo, sobre un fondo de pantalla oscuro o claro. */
    private val TINTA_CLARA = Tinta(
        texto = 0xFFFFFFFF.toInt(),
        suave = 0xE6FFFFFF.toInt(),
        exceso = 0xFFFF8A80.toInt(),
        alfaPista = 0.3f,
        sombra = true,
    )
    private val TINTA_OSCURA = Tinta(
        texto = 0xFF1C1B1F.toInt(),
        suave = 0xFF3B383E.toInt(),
        exceso = 0xFFB71C1C.toInt(),
        alfaPista = 0.3f,
        sombra = false,
    )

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
        // Lo que falte, con su valor por defecto al leerlo.
        for (clave in listOf(OPACIDAD, ESCALA_TEXTO, GROSOR)) {
            val v = datos[clave] as? Number
            if (v != null) e.putFloat(clave, v.toFloat()) else e.remove(clave)
        }
        for (clave in listOf(COLORES, FORMA)) e.putString(clave, datos[clave] as? String)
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

    /** Cada widget por separado: los textos se ajustan a su tamaño. */
    fun actualizar(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) manager.updateAppWidget(id, vista(context, manager.getAppWidgetOptions(id)))
        programarMedianoche(context)
    }

    private fun vista(context: Context, opciones: Bundle): RemoteViews {
        val p = preferencias(context)
        val opacidad = p.getFloat(OPACIDAD, 1f)
        val sistema = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            p.getString(COLORES, null) == "sistema"
        val noche = esNoche(context)
        // Sin fondo, la tinta la decide el fondo de pantalla. Con fondo, en
        // Android 12+ el lanzador elige la versión clara u oscura (null);
        // antes, la del modo del momento.
        val sobreFondo = when {
            opacidad > 0f -> null
            fondoDePantallaClaro(context) -> TINTA_OSCURA
            else -> TINTA_CLARA
        }
        val tintaFija = when {
            sobreFondo != null -> sobreFondo
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> null
            else -> tintaDeModo(context, noche, sistema = false)
        }

        val views = RemoteViews(
            context.packageName,
            if (sobreFondo?.sombra == true) R.layout.widget_balance_sombra else R.layout.widget_balance,
        )
        views.setOnClickPendingIntent(android.R.id.background, abrirApp(context))

        val forma = p.getString(FORMA, null)
        val pildora = forma == "pildora"
        if (opacidad <= 0f) {
            views.setViewVisibility(R.id.fondo, View.GONE)
        } else {
            FONDOS[forma]?.let { views.setImageViewResource(R.id.fondo, it) }
            if (opacidad < 1f) views.setInt(R.id.fondo, "setImageAlpha", (opacidad * 255).roundToInt())
            // Con el modo del sistema: el lanzador resuelve el recurso.
            if (sistema) views.setColor(R.id.fondo, "setColorFilter", R.color.widget_fondo_sistema)
        }

        // Hueco de cada columna (en vertical: el ancho mínimo y el alto máximo).
        val m = context.resources.displayMetrics
        val ancho = opciones.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH).takeIf { it > 0 } ?: ANCHO_DP
        val alto = opciones.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT).takeIf { it > 0 } ?: ALTO_DP
        // La píldora curva los extremos: más margen a los lados.
        val lado = MARGEN_LADO_DP + if (pildora) alto * 0.15f else 0f
        if (pildora) {
            views.setViewPadding(
                R.id.contenido,
                px(lado, m), px(MARGEN_ARRIBA_DP, m), px(lado, m), px(MARGEN_ABAJO_DP, m),
            )
        }
        val anchoColumna = px((ancho - 2 * lado) / ANILLOS.size - MARGEN_COLUMNA_DP, m).toFloat()
        val altoTextos = px((alto - MARGEN_ARRIBA_DP - MARGEN_ABAJO_DP) * PARTE_TEXTOS - MARGEN_NOMBRE_DP, m)

        val conDatos = p.contains(FECHA)
        val deHoy = p.getString(FECHA, null) == fechaDeHoy()
        val consumidos = ANILLOS.map { if (deHoy) p.getFloat(it.clave, 0f).toDouble() else 0.0 }
        val objetivos = ANILLOS.map { p.getFloat(it.clave + "Objetivo", 0f).toDouble() }
        // Sin datos (la app aún no se ha abierto) quedan los del diseño.
        val valores = ANILLOS.mapIndexed { i, a ->
            if (conDatos) "${entero(consumidos[i])} / ${entero(objetivos[i])}${a.unidadColumna}"
            else context.getString(R.string.widget_sin_dato)
        }
        val restantes = ANILLOS.indices.map { objetivos[it] - consumidos[it] }
        val restos = restantes.map { if (it < 0) "Exceso: ${entero(-it)}" else "Quedan ${entero(it)}" }
        val restosColumna = ANILLOS.mapIndexed { i, a ->
            if (conDatos) restos[i] + a.unidadColumna else ""
        }

        // El mismo tamaño en las cuatro columnas: el que quepa en todas.
        val escala = p.getFloat(ESCALA_TEXTO, 1f)
        var nombrePx = tamanoQueCabe(ANILLOS.map { it.nombre }, NOMBRE_SP * escala, true, anchoColumna, m)
        var valorPx = tamanoQueCabe(valores + restosColumna, VALOR_SP * escala, false, anchoColumna, m)
        val altura = (nombrePx + 2 * valorPx) * INTERLINEADO
        if (altura > altoTextos) {
            val minimo = sp(MINIMO_SP, m)
            nombrePx = max(minimo, nombrePx * altoTextos / altura)
            valorPx = max(minimo, valorPx * altoTextos / altura)
        }

        val grosor = p.getFloat(GROSOR, GROSOR_NORMAL)
        val ladoAnillo = min(LADO_MAX_PX, px(LADO_DP.toFloat(), m))
        val gris = context.getColor(R.color.widget_texto_suave)
        val sistemaClaro = if (sistema) coloresSistema(context, oscuro = false) else null
        val sistemaOscuro = if (sistema) coloresSistema(context, oscuro = true) else null
        // Las dos versiones que elige el lanzador (solo sin tinta fija).
        val tintaClara by lazy { tintaDeModo(context, false, sistema) }
        val tintaOscura by lazy { tintaDeModo(context, true, sistema) }
        ANILLOS.forEachIndexed { i, a ->
            views.setTextViewTextSize(a.nombreVista, TypedValue.COMPLEX_UNIT_PX, nombrePx)
            views.setTextViewTextSize(a.valor, TypedValue.COMPLEX_UNIT_PX, valorPx)
            views.setTextViewTextSize(a.resto, TypedValue.COMPLEX_UNIT_PX, valorPx)
            views.setTextViewText(a.valor, valores[i])
            views.setTextViewText(a.resto, restosColumna[i])
            val exceso = conDatos && restantes[i] < 0
            if (tintaFija != null) {
                views.setTextColor(a.nombreVista, tintaFija.texto)
                views.setTextColor(a.valor, tintaFija.texto)
                views.setTextColor(a.resto, if (exceso) tintaFija.exceso else tintaFija.suave)
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                // Recursos: el lanzador los resuelve con el modo del sistema.
                // Los de la app ya los pone el diseño.
                if (sistema) {
                    views.setColor(a.nombreVista, "setTextColor", R.color.widget_texto_sistema)
                    views.setColor(a.valor, "setTextColor", R.color.widget_texto_sistema)
                    views.setColor(a.resto, "setTextColor", R.color.widget_texto_suave_sistema)
                }
                if (exceso) views.setColor(a.resto, "setTextColor", R.color.widget_exceso)
            }
            if (!conDatos) return@forEachIndexed

            views.setContentDescription(
                a.columna,
                "${a.nombre}: ${entero(consumidos[i])} de ${entero(objetivos[i])} ${a.unidad}. " +
                    "${restos[i]} ${a.unidad}.",
            )
            val claro = sistemaClaro?.get(i) ?: p.getInt("claro$i", gris)
            val oscuro = sistemaOscuro?.get(i) ?: p.getInt("oscuro$i", gris)
            fun anillo(color: Int, tinta: Tinta) =
                pintar(context, consumidos[i], objetivos[i], color, tinta, grosor, ladoAnillo)
            if (tintaFija != null) {
                // Texto claro (fondo de pantalla oscuro o modo oscuro): los
                // colores del modo oscuro.
                val versionOscura = sobreFondo?.sombra ?: noche
                views.setImageViewBitmap(a.anillo, anillo(if (versionOscura) oscuro else claro, tintaFija))
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                views.setIcon(
                    a.anillo,
                    "setImageIcon",
                    Icon.createWithBitmap(anillo(claro, tintaClara)),
                    Icon.createWithBitmap(anillo(oscuro, tintaOscura)),
                )
            }
        }
        return views
    }

    /** Tinta con fondo (opaco o translúcido) en el modo claro u oscuro. */
    private fun tintaDeModo(context: Context, noche: Boolean, sistema: Boolean): Tinta {
        val c = contextoDeModo(context, noche)
        return Tinta(
            texto = c.getColor(if (sistema) R.color.widget_texto_sistema else R.color.widget_texto),
            suave = c.getColor(
                if (sistema) R.color.widget_texto_suave_sistema else R.color.widget_texto_suave,
            ),
            exceso = c.getColor(R.color.widget_exceso),
            alfaPista = 0.14f,
            sombra = false,
        )
    }

    /**
     * Anillos con los colores del sistema (los del fondo de pantalla): el
     * acento principal, el terciario, el secundario (más apagado) y el
     * principal girado hacia un tono vecino. Tono claro sobre oscuro y al
     * revés, como los de la paleta.
     */
    @RequiresApi(Build.VERSION_CODES.S)
    private fun coloresSistema(context: Context, oscuro: Boolean): List<Int> {
        fun acento(claro: Int, enOscuro: Int) = context.getColor(if (oscuro) enOscuro else claro)
        val a1 = acento(android.R.color.system_accent1_600, android.R.color.system_accent1_200)
        val a2 = acento(android.R.color.system_accent2_600, android.R.color.system_accent2_200)
        val a3 = acento(android.R.color.system_accent3_600, android.R.color.system_accent3_200)
        val hsv = FloatArray(3)
        Color.colorToHSV(a1, hsv)
        hsv[0] = (hsv[0] + 320f) % 360f
        return listOf(a1, a3, a2, Color.HSVToColor(hsv))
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

    /**
     * Anillo como el de la app (`NutrientRing`): pista tenue, tramo consumido
     * hasta el 100 %, el excedente en el color de exceso encima y el
     * porcentaje en el centro.
     */
    private fun pintar(
        context: Context,
        consumido: Double,
        objetivo: Double,
        color: Int,
        tinta: Tinta,
        grosorRelativo: Float,
        lado: Int,
    ): Bitmap {
        val bitmap = Bitmap.createBitmap(lado, lado, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val progreso = (if (objetivo > 0) consumido / objetivo else 0.0)
            .takeIf { it.isFinite() } ?: 0.0
        val grosor = lado * grosorRelativo
        val centro = lado / 2f
        val radio = (lado - grosor) / 2f
        val rect = RectF(centro - radio, centro - radio, centro + radio, centro + radio)

        val trazo = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = grosor
        }
        trazo.color = conAlfa(color, tinta.alfaPista)
        canvas.drawCircle(centro, centro, radio, trazo)

        trazo.strokeCap = Paint.Cap.ROUND
        val barrido = 360f * progreso.coerceIn(0.0, 1.0).toFloat()
        if (barrido > 0f) {
            trazo.color = color
            canvas.drawArc(rect, -90f, barrido, false, trazo)
        }
        if (progreso > 1) {
            trazo.color = tinta.exceso
            canvas.drawArc(rect, -90f, 360f * (progreso - 1).coerceIn(0.0, 1.0).toFloat(), false, trazo)
        }

        val texto = if (objetivo > 0) "${(progreso * 100).roundToLong()} %" else "—"
        val letra = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = if (progreso > 1) tinta.exceso else tinta.texto
            textAlign = Paint.Align.CENTER
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            textSize = lado * 0.22f
            if (tinta.sombra) setShadowLayer(lado * 0.03f, 0f, lado * 0.01f, 0xB3000000.toInt())
        }
        // Que quepa dentro del anillo (como el FittedBox de la app).
        val hueco = lado - 2 * (grosor + 2 * context.resources.displayMetrics.density)
        val ancho = letra.measureText(texto)
        if (ancho > hueco && hueco > 0) letra.textSize *= hueco / ancho
        canvas.drawText(texto, centro, centro - (letra.descent() + letra.ascent()) / 2, letra)
        return bitmap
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

    private fun px(dp: Float, m: DisplayMetrics): Int =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, dp, m).roundToInt()

    /** Respeta el tamaño de letra del sistema (también el no lineal de Android 14). */
    private fun sp(sp: Float, m: DisplayMetrics): Float =
        TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_SP, sp, m)

    private fun conAlfa(color: Int, alfa: Float): Int =
        (color and 0x00FFFFFF) or ((alfa * 255).roundToInt() shl 24)

    private fun numero(v: Any?): Float = (v as? Number)?.toFloat() ?: 0f

    // Los ARGB opacos superan 2^31 y llegan como Long: toInt() da el mismo color.
    private fun colores(v: Any?): List<Int> =
        (v as? List<*>)?.mapNotNull { (it as? Number)?.toInt() } ?: emptyList()

    /** Entero con separador de miles español, como `_fmt` de la app («1.234»). */
    private fun entero(v: Double): String {
        val n = if (v.isFinite()) v.roundToLong() else 0L
        val cifras = abs(n).toString()
        val s = StringBuilder()
        cifras.forEachIndexed { i, c ->
            if (i > 0 && (cifras.length - i) % 3 == 0) s.append('.')
            s.append(c)
        }
        return if (n < 0) "-$s" else s.toString()
    }
}
