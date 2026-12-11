package com.example.cal_counter

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.WindowInsets
import android.widget.FrameLayout
import android.widget.RadioGroup
import android.widget.SeekBar
import android.widget.TextView
import kotlin.math.roundToInt

/**
 * Ajustes de un widget «Balance del día»: mantenerlo pulsado → Ajustes
 * (Android 12+; antes, al colocarlo). Arriba, el widget tal cual sobre el
 * fondo de pantalla; abajo, colores, modo y transparencia. Cada cambio se
 * guarda y se aplica al momento; «atrás» sale.
 */
class WidgetConfigActivity : Activity() {
    private var id = AppWidgetManager.INVALID_APPWIDGET_ID
    private lateinit var estilo: WidgetEstilo
    private lateinit var manager: AppWidgetManager

    private val modos = mapOf(
        WidgetEstilo.Modo.AUTOMATICO to R.id.modo_automatico,
        WidgetEstilo.Modo.CLARO to R.id.modo_claro,
        WidgetEstilo.Modo.OSCURO to R.id.modo_oscuro,
    )

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        manager = AppWidgetManager.getInstance(this)
        id = intent?.getIntExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id) ?: id
        // Pública para el lanzador: solo widgets de esta app.
        if (manager.getAppWidgetInfo(id)?.provider?.className != BalanceWidgetProvider::class.java.name) {
            finish()
            return
        }
        // Aceptado aunque se salga con «atrás»: lo elegido ya está guardado.
        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id))
        setContentView(R.layout.activity_widget_config)
        ajustarABarras()
        estilo = BalanceWidget.estilo(this, id)

        val colores = findViewById<RadioGroup>(R.id.colores)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            colores.check(if (estilo.coloresSistema) R.id.colores_sistema else R.id.colores_app)
            colores.setOnCheckedChangeListener { _, elegido ->
                cambiar(estilo.copy(coloresSistema = elegido == R.id.colores_sistema))
            }
        } else {
            // Sin colores del sistema antes de Android 12.
            colores.visibility = View.GONE
            findViewById<View>(R.id.titulo_colores).visibility = View.GONE
        }

        val modo = findViewById<RadioGroup>(R.id.modo)
        modo.check(modos.getValue(estilo.modo))
        modo.setOnCheckedChangeListener { _, elegido ->
            cambiar(estilo.copy(modo = modos.entries.first { it.value == elegido }.key))
        }

        val transparencia = findViewById<SeekBar>(R.id.transparencia)
        transparencia.progress = estilo.transparencia
        transparencia.setOnSeekBarChangeListener(object : SeekBar.OnSeekBarChangeListener {
            // Al arrastrar, solo la vista previa; al soltar, también el widget.
            override fun onProgressChanged(barra: SeekBar, valor: Int, delUsuario: Boolean) {
                if (delUsuario) cambiar(estilo.copy(opacidad = 1 - valor / 100f), guardar = false)
            }

            override fun onStartTrackingTouch(barra: SeekBar) {}

            override fun onStopTrackingTouch(barra: SeekBar) = cambiar(estilo)
        })
        // Antes de Android 12 no hay onUpdate al colocarlo con ajustes.
        cambiar(estilo)
    }

    private fun cambiar(nuevo: WidgetEstilo, guardar: Boolean = true) {
        estilo = nuevo
        if (guardar) {
            BalanceWidget.guardarEstilo(this, id, nuevo)
            BalanceWidget.actualizar(this, manager, intArrayOf(id))
        }
        findViewById<TextView>(R.id.titulo_transparencia).text =
            getString(R.string.widget_ajustes_transparencia, nuevo.transparencia)
        // Casi sin fondo, el texto lo decide el fondo de pantalla, no el modo.
        val conFondo = nuevo.opacidad >= BalanceWidget.OPACIDAD_SOBRE_FONDO
        modos.values.forEach { findViewById<View>(it).isEnabled = conFondo }
        findViewById<View>(R.id.modo_sin_fondo).visibility = if (conFondo) View.GONE else View.VISIBLE

        // A su tamaño (el primero que da el lanzador), o más pequeño si no cabe.
        val previa = findViewById<FrameLayout>(R.id.vista_previa)
        val tamano = BalanceWidget.tamanos(manager.getAppWidgetOptions(id)).first()
        val (ancho, alto) = dp(tamano.width) to dp(tamano.height)
        val vista = BalanceWidget.vistaPrevia(this, nuevo, tamano).apply(this, previa)
        previa.removeAllViews()
        previa.addView(vista, FrameLayout.LayoutParams(ancho, alto, Gravity.CENTER))
        previa.post {
            val hueco = minOf(
                (previa.width - previa.paddingLeft - previa.paddingRight).toFloat() / ancho,
                (previa.height - previa.paddingTop - previa.paddingBottom).toFloat() / alto,
            )
            val escala = if (hueco > 0) minOf(1f, hueco) else 1f
            vista.scaleX = escala
            vista.scaleY = escala
        }
    }

    /**
     * Android 15+ dibuja bajo las barras del sistema: la vista previa baja
     * de la de estado y el panel sube de la de navegación.
     */
    private fun ajustarABarras() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.VANILLA_ICE_CREAM) return
        val previa = findViewById<View>(R.id.vista_previa)
        val opciones = findViewById<View>(R.id.opciones)
        val (arriba, abajo) = previa.paddingTop to opciones.paddingBottom
        findViewById<View>(R.id.raiz).setOnApplyWindowInsetsListener { _, insets ->
            val barras = insets.getInsets(WindowInsets.Type.systemBars())
            previa.setPadding(previa.paddingLeft, arriba + barras.top, previa.paddingRight, previa.paddingBottom)
            opciones.setPadding(
                opciones.paddingLeft, opciones.paddingTop, opciones.paddingRight, abajo + barras.bottom,
            )
            insets
        }
    }

    /** Lo contrario de la opacidad, en %: lo que muestra la barra. */
    private val WidgetEstilo.transparencia get() = ((1 - opacidad) * 100).roundToInt()

    private fun dp(valor: Float): Int = BalanceWidget.px(valor, resources.displayMetrics).roundToInt()
}
