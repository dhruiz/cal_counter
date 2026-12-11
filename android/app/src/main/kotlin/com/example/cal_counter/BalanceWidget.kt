package com.example.cal_counter

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.drawable.Icon
import android.os.Build
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale
import kotlin.math.abs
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
 */
class BalanceWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        BalanceWidget.actualizar(context, manager, ids)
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

    /** Grosor del trazo respecto al diámetro (el de `NutrientRing`). */
    private const val GROSOR = 0.09f

    /** Lado de los anillos dibujados; el diseño los encaja en su hueco. */
    private const val LADO_DP = 96
    private const val LADO_MAX_PX = 288

    private class Anillo(
        /** Clave del mensaje y de las preferencias (`BalanceWidgetData`). */
        val clave: String,
        val nombre: String,
        /** Unidad de los textos de la columna (las kcal no la repiten). */
        val unidadColumna: String,
        val unidad: String,
        val columna: Int,
        val anillo: Int,
        val valor: Int,
        val resto: Int,
    )

    // En el orden de `coloresClaros`/`coloresOscuros`.
    private val ANILLOS = listOf(
        Anillo(
            "kcal", "Calorías", "", "kcal",
            R.id.columna_kcal, R.id.anillo_kcal, R.id.valor_kcal, R.id.resto_kcal,
        ),
        Anillo(
            "proteinas", "Proteínas", " g", "g",
            R.id.columna_proteinas, R.id.anillo_proteinas,
            R.id.valor_proteinas, R.id.resto_proteinas,
        ),
        Anillo(
            "grasas", "Grasas", " g", "g",
            R.id.columna_grasas, R.id.anillo_grasas, R.id.valor_grasas, R.id.resto_grasas,
        ),
        Anillo(
            "carbohidratos", "Carbohidratos", " g", "g",
            R.id.columna_carbohidratos, R.id.anillo_carbohidratos,
            R.id.valor_carbohidratos, R.id.resto_carbohidratos,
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

    fun actualizar(context: Context, manager: AppWidgetManager, ids: IntArray) {
        manager.updateAppWidget(ids, vista(context))
        programarMedianoche(context)
    }

    private fun vista(context: Context): RemoteViews {
        val views = RemoteViews(context.packageName, R.layout.widget_balance)
        views.setOnClickPendingIntent(android.R.id.background, abrirApp(context))
        val p = preferencias(context)
        // Sin datos (la app aún no se ha abierto): anillos vacíos del diseño.
        if (!p.contains(FECHA)) return views

        val deHoy = p.getString(FECHA, null) == fechaDeHoy()
        val lado = min(
            LADO_MAX_PX,
            (LADO_DP * context.resources.displayMetrics.density).roundToInt(),
        )
        val noche = esNoche(context)
        val gris = context.getColor(R.color.widget_texto_suave)
        ANILLOS.forEachIndexed { i, a ->
            val consumido = if (deHoy) p.getFloat(a.clave, 0f).toDouble() else 0.0
            val objetivo = p.getFloat(a.clave + "Objetivo", 0f).toDouble()
            val resto = objetivo - consumido
            val exceso = resto < 0
            val restoTexto =
                if (exceso) "Exceso: ${entero(-resto)}" else "Quedan ${entero(resto)}"

            views.setTextViewText(
                a.valor,
                "${entero(consumido)} / ${entero(objetivo)}${a.unidadColumna}",
            )
            views.setTextViewText(a.resto, restoTexto + a.unidadColumna)
            views.setContentDescription(
                a.columna,
                "${a.nombre}: ${entero(consumido)} de ${entero(objetivo)} ${a.unidad}. " +
                    "$restoTexto ${a.unidad}.",
            )

            val claro = p.getInt("claro$i", gris)
            val oscuro = p.getInt("oscuro$i", gris)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                // El lanzador elige la versión según el modo oscuro del sistema
                // y la cambia sola si este cambia.
                views.setIcon(
                    a.anillo,
                    "setImageIcon",
                    Icon.createWithBitmap(pintar(context, consumido, objetivo, claro, false, lado)),
                    Icon.createWithBitmap(pintar(context, consumido, objetivo, oscuro, true, lado)),
                )
                if (exceso) views.setColor(a.resto, "setTextColor", R.color.widget_exceso)
            } else {
                views.setImageViewBitmap(
                    a.anillo,
                    pintar(context, consumido, objetivo, if (noche) oscuro else claro, noche, lado),
                )
                if (exceso) views.setTextColor(a.resto, context.getColor(R.color.widget_exceso))
            }
        }
        return views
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
        noche: Boolean,
        lado: Int,
    ): Bitmap {
        val colores = contextoDeModo(context, noche)
        val colorExceso = colores.getColor(R.color.widget_exceso)
        val colorTexto = colores.getColor(R.color.widget_texto)

        val bitmap = Bitmap.createBitmap(lado, lado, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val progreso = (if (objetivo > 0) consumido / objetivo else 0.0)
            .takeIf { it.isFinite() } ?: 0.0
        val grosor = lado * GROSOR
        val centro = lado / 2f
        val radio = (lado - grosor) / 2f
        val rect = RectF(centro - radio, centro - radio, centro + radio, centro + radio)

        val trazo = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = grosor
        }
        trazo.color = conAlfa(color, 0.14f)
        canvas.drawCircle(centro, centro, radio, trazo)

        val barrido = 360f * progreso.coerceIn(0.0, 1.0).toFloat()
        if (barrido > 0f) {
            trazo.color = color
            trazo.strokeCap = Paint.Cap.ROUND
            canvas.drawArc(rect, -90f, barrido, false, trazo)
        }
        if (progreso > 1) {
            trazo.color = colorExceso
            trazo.strokeCap = Paint.Cap.ROUND
            canvas.drawArc(rect, -90f, 360f * (progreso - 1).coerceIn(0.0, 1.0).toFloat(), false, trazo)
        }

        val texto = if (objetivo > 0) "${(progreso * 100).roundToLong()} %" else "—"
        val letra = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = if (progreso > 1) colorExceso else colorTexto
            textAlign = Paint.Align.CENTER
            typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)
            textSize = lado * 0.22f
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
