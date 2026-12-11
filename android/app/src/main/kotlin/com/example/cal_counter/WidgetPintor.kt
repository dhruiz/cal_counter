package com.example.cal_counter

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.min
import kotlin.math.roundToInt
import kotlin.math.roundToLong
import kotlin.math.sin

/** Colores con los que se pinta el widget en un modo (claro u oscuro). */
internal class Tinta(
    val texto: Int,
    val suave: Int,
    val exceso: Int,
    /** Color opaco del fondo; su opacidad, aparte. */
    val fondo: Int,
    val opacidad: Float,
    val alfaPista: Float,
    /** Texto claro sobre el fondo de pantalla: con sombra. */
    val sombra: Boolean,
    /** Colores de los cuatro anillos. */
    val anillos: List<Int>,
)

/** Lo consumido y el objetivo de cada anillo: kcal, proteínas, grasas y carbohidratos. */
internal class Balance(
    /** Falso si la app aún no ha enviado nada. */
    val conDatos: Boolean,
    val consumidos: List<Double>,
    val objetivos: List<Double>,
) {
    fun restante(i: Int): Double = objetivos[i] - consumidos[i]

    fun progreso(i: Int): Double =
        (if (objetivos[i] > 0) consumidos[i] / objetivos[i] else 0.0).takeIf { it.isFinite() } ?: 0.0

    fun porcentaje(i: Int): String =
        if (objetivos[i] > 0) "${(progreso(i) * 100).roundToLong()} %" else "—"
}

/** Entero con separador de miles español, como `_fmt` de la app («1.234»). */
internal fun entero(v: Double): String {
    val n = if (v.isFinite()) v.roundToLong() else 0L
    val cifras = abs(n).toString()
    val s = StringBuilder()
    cifras.forEachIndexed { i, c ->
        if (i > 0 && (cifras.length - i) % 3 == 0) s.append('.')
        s.append(c)
    }
    return if (n < 0) "-$s" else s.toString()
}

/**
 * Dibujos del widget «Balance del día» (`BalanceWidget`): el anillo suelto
 * de las cuatro columnas y los diseños pequeños, que van enteros en una
 * imagen (forma, anillos y textos), como los widgets de Google que cambian
 * de forma con el tamaño.
 */
internal object WidgetPintor {
    /** Grosor del anillo suelto respecto al diámetro (el de `NutrientRing`). */
    private const val GROSOR = 0.09f
    private const val SOMBRA = 0xB3000000.toInt()
    private val LETRA = Typeface.create("sans-serif-medium", Typeface.NORMAL)
    private val CORTOS = listOf("kcal", "Prot.", "Grasas", "Carb.")

    /** Anillo de una columna con el porcentaje dentro. */
    fun anilloSuelto(lado: Int, b: Balance, i: Int, t: Tinta): Bitmap = lienzo(lado, lado) { c ->
        val centro = lado / 2f
        anilloConPorcentaje(c, b, i, t, centro, centro, lado.toFloat(), GROSOR, 0.22f)
    }

    /**
     * Cuadrado o alto y estrecho: una «galleta» con los cuatro anillos uno
     * dentro de otro y, en el centro, las kcal que quedan.
     */
    fun compacto(w: Int, h: Int, b: Balance, t: Tinta): Bitmap = lienzo(w, h) { c ->
        val lado = min(w, h).toFloat()
        val cx = w / 2f
        val cy = h / 2f
        galleta(c, cx, cy, lado / 2f, t)

        val grosor = lado * 0.045f
        val paso = grosor * 1.25f
        var radio = lado * 0.4f - grosor / 2
        for (i in 0 until 4) {
            anillo(c, cx, cy, radio, grosor, b.progreso(i), t.anillos[i], t)
            radio -= paso
        }
        val hueco = 2 * (radio + paso - grosor)
        kcal(c, b, t, cx, cy, hueco, hueco * 0.8f, "kcal")
    }

    /** Ancho y bajo: una píldora con los cuatro anillos en fila. */
    fun fila(w: Int, h: Int, b: Balance, t: Tinta): Bitmap = lienzo(w, h) { c ->
        pildora(c, w, h, t)
        val margen = h * 0.3f
        val hueco = (w - 2 * margen) / 4
        val diametro = min(h * 0.8f, hueco * 0.92f)
        val cy = h / 2f
        for (i in 0 until 4) {
            val cx = margen + hueco * (i + 0.5f)
            val interior = anilloConPorcentaje(c, b, i, t, cx, cy, diametro, GROSOR, 0.22f, -0.08f)
            texto(c, CORTOS[i], cx, cy + diametro * 0.17f, letra(diametro * 0.13f, t.suave, t), interior * 0.85f)
        }
    }

    /** Estrecho y bajo: una píldora con el anillo de las kcal y lo que queda. */
    fun estrecho(w: Int, h: Int, b: Balance, t: Tinta): Bitmap = lienzo(w, h) { c ->
        pildora(c, w, h, t)
        val cy = h / 2f
        anilloConPorcentaje(c, b, 0, t, h / 2f, cy, h * 0.74f, 0.1f, 0.24f)
        val inicio = h * 0.95f
        val ancho = w - inicio - h * 0.3f
        kcal(c, b, t, inicio + ancho / 2, cy, h.toFloat(), ancho, "kcal quedan")
    }

    private inline fun lienzo(w: Int, h: Int, pintar: (Canvas) -> Unit): Bitmap =
        Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888).also { pintar(Canvas(it)) }

    /**
     * Anillo [i] de [diametro] (grosor relativo [grosorRel]) con su
     * porcentaje dentro, desplazado [dy] × diámetro. Devuelve el hueco
     * interior.
     */
    private fun anilloConPorcentaje(
        c: Canvas, b: Balance, i: Int, t: Tinta, cx: Float, cy: Float,
        diametro: Float, grosorRel: Float, letraRel: Float, dy: Float = 0f,
    ): Float {
        val grosor = diametro * grosorRel
        anillo(c, cx, cy, (diametro - grosor) / 2, grosor, b.progreso(i), t.anillos[i], t)
        val interior = diametro - 2.6f * grosor
        val color = if (b.progreso(i) > 1) t.exceso else t.texto
        texto(c, b.porcentaje(i), cx, cy + diametro * dy, letra(diametro * letraRel, color, t), interior)
        return interior
    }

    /**
     * Las kcal que quedan en grande y [etiqueta] debajo (o «kcal de más»),
     * centradas en (cx, cy) dentro de [alto] × [ancho].
     */
    private fun kcal(
        c: Canvas, b: Balance, t: Tinta, cx: Float, cy: Float, alto: Float, ancho: Float, etiqueta: String,
    ) {
        val resto = b.restante(0)
        val exceso = resto < 0
        texto(
            c, if (b.conDatos) entero(abs(resto)) else "—", cx, cy - alto * 0.09f,
            letra(alto * 0.33f, if (exceso) t.exceso else t.texto, t), ancho,
        )
        texto(
            c, if (exceso) "kcal de más" else etiqueta, cx, cy + alto * 0.22f,
            letra(alto * 0.155f, t.suave, t), ancho,
        )
    }

    /** Pista tenue, tramo consumido hasta el 100 % y el excedente encima. */
    private fun anillo(
        c: Canvas, cx: Float, cy: Float, radio: Float, grosor: Float,
        progreso: Double, color: Int, t: Tinta,
    ) {
        val trazo = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = grosor
            this.color = conAlfa(color, t.alfaPista)
        }
        c.drawCircle(cx, cy, radio, trazo)
        trazo.strokeCap = Paint.Cap.ROUND
        val rect = RectF(cx - radio, cy - radio, cx + radio, cy + radio)
        if (progreso > 0) {
            trazo.color = color
            c.drawArc(rect, -90f, 360f * progreso.coerceAtMost(1.0).toFloat(), false, trazo)
        }
        if (progreso > 1) {
            trazo.color = t.exceso
            c.drawArc(rect, -90f, 360f * (progreso - 1).coerceAtMost(1.0).toFloat(), false, trazo)
        }
    }

    private fun letra(tamano: Float, color: Int, t: Tinta) = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        this.color = color
        textAlign = Paint.Align.CENTER
        typeface = LETRA
        textSize = tamano
        if (t.sombra) setShadowLayer(tamano * 0.14f, 0f, tamano * 0.05f, SOMBRA)
    }

    /** [s] centrado en (cx, cy), más pequeño si no cabe en [ancho]. */
    private fun texto(c: Canvas, s: String, cx: Float, cy: Float, letra: Paint, ancho: Float) {
        val medida = letra.measureText(s)
        if (medida > ancho && ancho > 0) letra.textSize *= ancho / medida
        c.drawText(s, cx, cy - (letra.descent() + letra.ascent()) / 2, letra)
    }

    private fun relleno(t: Tinta) = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = conAlfa(t.fondo, t.opacidad)
    }

    private fun pildora(c: Canvas, w: Int, h: Int, t: Tinta) {
        if (t.opacidad > 0f) c.drawRoundRect(0f, 0f, w.toFloat(), h.toFloat(), h / 2f, h / 2f, relleno(t))
    }

    /** Círculo con nueve ondas suaves en el borde (la «galleta» de Material). */
    private fun galleta(c: Canvas, cx: Float, cy: Float, radio: Float, t: Tinta) {
        if (t.opacidad <= 0f) return
        val ruta = Path()
        val pasos = 360
        for (k in 0..pasos) {
            val angulo = 2 * PI * k / pasos
            val r = radio * (1 - 0.05f * (1 - cos(9 * angulo)).toFloat() / 2)
            val x = cx + r * cos(angulo).toFloat()
            val y = cy + r * sin(angulo).toFloat()
            if (k == 0) ruta.moveTo(x, y) else ruta.lineTo(x, y)
        }
        ruta.close()
        c.drawPath(ruta, relleno(t))
    }

    private fun conAlfa(color: Int, alfa: Float): Int =
        (color and 0x00FFFFFF) or ((alfa * 255).roundToInt() shl 24)
}
