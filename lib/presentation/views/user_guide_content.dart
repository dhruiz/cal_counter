import 'package:flutter/material.dart';

/// Contenido de la guía de uso (Ajustes → Guía de uso). Cada sección es una
/// pestaña o zona de la app; cada tema, una pantalla o función; cada punto,
/// una acción («qué tocar») con su explicación. Al añadir o cambiar una
/// función de la app, actualizar aquí su punto.
class GuideItem {
  /// Lo que se toca o se ve, con el nombre que tiene en la app.
  final String accion;

  /// Qué hace y cómo, en una o dos frases.
  final String detalle;

  const GuideItem(this.accion, this.detalle);
}

class GuideTopic {
  /// Identificador único (para el índice y los tests).
  final String id;
  final String titulo;
  final String? intro;
  final List<GuideItem> puntos;

  const GuideTopic({
    required this.id,
    required this.titulo,
    this.intro,
    required this.puntos,
  });
}

class GuideSection {
  final String id;
  final String titulo;
  final IconData icono;
  final String? intro;
  final List<GuideTopic> temas;

  const GuideSection({
    required this.id,
    required this.titulo,
    required this.icono,
    this.intro,
    required this.temas,
  });
}

const List<GuideSection> guiaDeUso = [
  // ---------------------------------------------------------------------------
  GuideSection(
    id: 'conceptos',
    titulo: 'Primeros pasos',
    icono: Icons.lightbulb_outline,
    intro:
        'La app gira alrededor de tu lista de alimentos (el repertorio): el '
        'contador de calorías, las recetas y la compra usan los mismos '
        'alimentos. Todo se guarda en el móvil y funciona sin internet.',
    temas: [
      GuideTopic(
        id: 'ideas',
        titulo: 'Ideas clave',
        puntos: [
          GuideItem(
            'Repertorio',
            'Tus alimentos y productos, cada uno con su tabla nutricional por '
                '100 g o 100 ml. Lo comparten Calorías, Recetas y Compras.',
          ),
          GuideItem(
            'Alimento pendiente',
            'Le falta alguno de los cuatro datos esenciales: kcal, proteínas, '
                'grasas o carbohidratos. Se puede comprar y usar en recetas, '
                'pero no registrar en el día hasta completarlo.',
          ),
          GuideItem(
            'Sin tabla nutricional',
            'Para lo que se vende sin tabla (romero seco en frasco, '
                'especias...): márcalo en el alimento y deja de estar '
                'pendiente. No se registra en el día y en las recetas no '
                'cuenta en el cálculo, como si estuviera ignorado.',
          ),
          GuideItem(
            'Porción casera',
            'Una equivalencia como «1 diente = 5 g» o «1 vaso = 250 ml». '
                'Sirve de atajo al registrar y para calcular recetas escritas '
                'en dientes, tazas o cucharadas.',
          ),
          GuideItem(
            'Presentación',
            'Cada envase de un alimento (brick 1 L, pack de 6...), con su '
                'código de barras y su contenido neto para comparar el precio '
                'por kg, litro o unidad.',
          ),
          GuideItem(
            'Cada receta es un alimento',
            'Al guardar una receta se crea el alimento «Nombre · Receta» con '
                'su tabla por 100 g, que se actualiza solo. En Calorías se '
                'registra por los gramos de tu plato.',
          ),
          GuideItem(
            'Exacta o aproximada',
            'Una receta es exacta si todos sus ingredientes tienen datos y '
                'has introducido el peso final. Si no, se calcula con lo que '
                'hay y se marca como aproximada.',
          ),
          GuideItem(
            'En casa',
            'Lo que tienes en casa, estimado: lo comprado y lo cocinado menos '
                'lo apuntado en Calorías y lo gastado al cocinar. No será '
                'exacto (otros cocinan, no todo se apunta): cuéntalo de vez en '
                'cuando, cuesta dos toques.',
          ),
          GuideItem(
            'No alimentario',
            'Limpieza, higiene, hogar...: sin tabla nutricional, nunca '
                'pendiente y fuera del contador, pero con compras y precios.',
          ),
          GuideItem(
            'Números',
            'Todos los campos numéricos aceptan coma o punto decimal.',
          ),
        ],
      ),
      GuideTopic(
        id: 'bienvenida',
        titulo: 'Primer arranque',
        intro: 'La primera vez, con la app vacía, eliges cómo empezar:',
        puntos: [
          GuideItem(
            'Importar mis datos de la versión anterior',
            'Solo aparece si hay datos de la versión antigua de la app. Trae '
                'alimentos, productos, compras, recetas y listas sin tocar el '
                'archivo original.',
          ),
          GuideItem(
            'Empezar con frutas y verduras',
            'Carga 229 frutas, verduras y hortalizas con su tabla nutricional '
                '(fuentes CIQUAL y USDA) y su nombre en español y alemán.',
          ),
          GuideItem(
            'Restaurar un respaldo o importar un repertorio',
            'Abre un archivo .json, .tsv o .db.',
          ),
          GuideItem(
            'Empezar vacío',
            'Irás creando tus alimentos al escanearlos o comprarlos.',
          ),
        ],
      ),
      GuideTopic(
        id: 'navegacion',
        titulo: 'Moverse por la app',
        puntos: [
          GuideItem(
            'Pestañas de abajo',
            'Calorías, Alimentos, Recetas y Compras. Alimentos lleva un número '
                'con los pendientes de completar.',
          ),
          GuideItem(
            'Engranaje ⚙',
            'Arriba a la derecha en cada pestaña. Abre el menú con esta guía, '
                'Datos y respaldos, Categorías y pasillos, Recipientes de '
                'cocina, Datos personales, Apariencia y el tema oscuro.',
          ),
          GuideItem(
            'Icono de la casa',
            'Arriba en Alimentos y en Compras: abre «En casa», con lo que '
                'tienes y lo que se acaba.',
          ),
          GuideItem(
            'Escáner de códigos',
            'Apunta al código de barras. Siempre puedes escribirlo a mano '
                '(«A mano» o «Escribir código») y, con poca luz, encender la '
                'linterna.',
          ),
        ],
      ),
    ],
  ),

  // ---------------------------------------------------------------------------
  GuideSection(
    id: 'calorias',
    titulo: 'Calorías',
    icono: Icons.local_fire_department_outlined,
    intro: 'Lo que comes hoy frente a tus objetivos.',
    temas: [
      GuideTopic(
        id: 'balance',
        titulo: 'Balance nutricional del día',
        puntos: [
          GuideItem(
            'Anillos',
            'Calorías, proteínas, grasas y carbohidratos consumidos frente al '
                'objetivo, con lo que queda o el exceso.',
          ),
          GuideItem(
            'Grasas saturadas, azúcares y sal',
            'Totales del día. Solo suman los alimentos que tienen ese dato, y '
                'se avisa si a alguno le falta.',
          ),
          GuideItem(
            'Objetivos',
            'Salen de Datos personales (engranaje). Los carbohidratos son lo '
                'que queda de las kcal tras las proteínas y las grasas.',
          ),
          GuideItem(
            'Widget en la pantalla de inicio',
            'Los cuatro anillos de hoy sin abrir la app. Mantén pulsado un '
                'hueco de la pantalla de inicio, toca Widgets y elige '
                '«Balance del día» de CalCounter. Se actualiza al registrar o '
                'borrar una ingesta y al cambiar los objetivos o la paleta, y '
                'a medianoche vuelve a empezar. Tócalo para abrir la app.',
          ),
          GuideItem(
            'Tamaño y forma del widget',
            'Mantenlo pulsado y arrastra sus bordes: desde 2 × 1 celdas. '
                'Cambia de forma con el tamaño: grande, cuatro columnas con '
                'lo comido, el objetivo y lo que queda; ancho y bajo, una '
                'píldora con los cuatro anillos; cuadrado, los cuatro anillos '
                'uno dentro de otro con las kcal que quedan; y pequeño, una '
                'píldora con las kcal.',
          ),
          GuideItem(
            'Ajustes del widget',
            'Mantenlo pulsado y toca Ajustes (en Android 11 o anterior salen '
                'al colocarlo). Con la vista previa sobre tu fondo de pantalla '
                'eliges los colores (desde Android 12, los del sistema, a '
                'juego con el fondo de pantalla y los iconos, o los de la '
                'app), el modo (como el móvil, claro u oscuro) y la '
                'transparencia. Con mucha transparencia, el texto se pone '
                'claro u oscuro según el fondo de pantalla. Cada widget tiene '
                'sus ajustes.',
          ),
        ],
      ),
      GuideTopic(
        id: 'registrar',
        titulo: 'Registrar ingesta de...',
        puntos: [
          GuideItem(
            'Buscar',
            'Escribe parte del nombre o de la marca (sin tildes, en singular o '
                'plural) o un código de barras. Con 4 letras o más también '
                'encuentra palabras que las llevan dentro («kohl» → Weißkohl). '
                'Sin texto se ven tus «Usados con frecuencia».',
          ),
          GuideItem(
            'Escanear envase',
            'Lee el código de barras. Si no está registrado, puedes dar de '
                'alta un alimento nuevo (con su tabla) o añadir el código como '
                'otra presentación de uno que ya tienes. Una etiqueta de '
                'báscula ya aprendida se reconoce y, si marca el peso, '
                'precarga los gramos.',
          ),
          GuideItem(
            'Tocar un alimento',
            'Abre «Agregar...»: escribe la cantidad en g o ml (se propone la '
                'que cabe en tus objetivos), usa una porción casera como atajo '
                'y elige la comida o «Nueva Comida». Confirma con «Ok».',
          ),
          GuideItem(
            'Mantener pulsado un alimento',
            'Ver ficha, Editar o Quitar de «usados con frecuencia».',
          ),
          GuideItem(
            'Crear «...» / Crear alimento nuevo',
            'Si no lo encuentras, lo creas con el texto que buscabas.',
          ),
          GuideItem(
            'Alimento pendiente',
            'No se puede registrar: la app ofrece completar su tabla (o ir a '
                'su receta, si es el alimento de una receta).',
          ),
          GuideItem(
            'Se descuenta de «En casa»',
            'Lo que registras se resta de lo que hay en casa (del plato, si es '
                'una receta). Si lo quitas del día, vuelve a sumarse.',
          ),
          GuideItem(
            'Alimento de una receta aproximada',
            'Se registra igual, pero avisa de que su valor es aproximado y '
                'por qué (por ejemplo, falta el peso final).',
          ),
        ],
      ),
      GuideTopic(
        id: 'gestionar',
        titulo: 'Gestionar ingestas del día',
        puntos: [
          GuideItem(
            'Tocar una comida',
            'Muestra sus alimentos. «Editar cantidad» recalcula sus valores en '
                'proporción; también puedes eliminar un alimento.',
          ),
          GuideItem(
            'Mantener pulsada una comida',
            'Renombrar, Guardar como alimento (crea un alimento con su tabla '
                'por 100 g a partir del peso total de la preparación) o '
                'Eliminar.',
          ),
          GuideItem(
            'Exportar Día',
            'Guarda un archivo .csv (separado por tabuladores) con lo comido y '
                'los totales. Tras exportar con éxito, el día se vacía (lo '
                'comido sigue descontado de «En casa»).',
          ),
          GuideItem(
            'Eliminar Día',
            'Borra todas las comidas de hoy, como si no se hubieran comido: '
                'lo que descontaban de «En casa» vuelve.',
          ),
        ],
      ),
      GuideTopic(
        id: 'nuevo_dia',
        titulo: 'Nuevo día',
        puntos: [
          GuideItem(
            'Aviso «Nuevo Día Detectado»',
            'Si quedaron comidas de un día anterior, al abrir la app eliges '
                'Exportar (y vaciar), Descartar o Cancelar. Exportar y '
                'Descartar mantienen lo comido descontado de «En casa». Si la '
                'app sigue '
                'abierta pasada la medianoche, cambia sola al día nuevo.',
          ),
        ],
      ),
    ],
  ),

  // ---------------------------------------------------------------------------
  GuideSection(
    id: 'alimentos',
    titulo: 'Alimentos',
    icono: Icons.kitchen_outlined,
    intro: 'Tu repertorio: crear, completar y consultar alimentos.',
    temas: [
      GuideTopic(
        id: 'lista_alimentos',
        titulo: 'Lista, búsqueda y filtros',
        puntos: [
          GuideItem(
            'Buscar',
            'Por nombre, marca o código, sin tildes y con sinónimos. Primero '
                'salen los que empiezan por lo que escribes y después, si '
                'escribes 4 letras o más, los que lo llevan dentro de una '
                'palabra («hack» → Rinderhackfleisch).',
          ),
          GuideItem(
            'Escanear código',
            'Abre el alimento con ese código. Si no existe, te ofrece darlo de '
                'alta o añadirlo como otra presentación de uno que ya tienes.',
          ),
          GuideItem(
            'Filtros',
            'Todos, Pendientes, Envasados, Genéricos, Preparados (incluye los '
                'alimentos de tus recetas), No alimentarios y Archivados.',
          ),
          GuideItem(
            'Categoría',
            'Chip para ver solo una categoría, todas o «Sin categoría».',
          ),
          GuideItem(
            'Aviso de pendientes',
            'Cuántos alimentos tienen la tabla incompleta (no cuentan los '
                'marcados «Sin tabla nutricional»). Tócalo para verlos, '
                'primero los usados en recetas y los comprados hace poco.',
          ),
          GuideItem(
            'Alimento / Nuevo alimento',
            'Da de alta uno nuevo. Si buscabas algo que no existe, «Crear '
                '«...»» lo crea con ese nombre.',
          ),
          GuideItem(
            'Línea «En casa»',
            'Debajo de cada alimento que sigues, cuánto queda. Tócala para '
                'contarlo.',
          ),
          GuideItem('Tocar un alimento', 'Abre su ficha.'),
        ],
      ),
      GuideTopic(
        id: 'ficha',
        titulo: 'Ficha de un alimento',
        puntos: [
          GuideItem('Editar (lápiz)', 'Abre el formulario del alimento.'),
          GuideItem(
            'Menú ⋮',
            'Archivar (lo oculta sin borrarlo) o Desarchivar, y Eliminar. Si '
                'tiene compras, en vez de borrarse se archiva.',
          ),
          GuideItem('Chip de categoría', 'Cambia la categoría.'),
          GuideItem(
            'Tabla nutricional',
            'Por 100 g o 100 ml, con su origen (a mano, de la etiqueta, '
                'importada o calculada de una receta) y una columna por '
                'porción casera. Si el alimento está marcado «Sin tabla '
                'nutricional», en su lugar lo indica (chip «Sin tabla») y no '
                'ofrece «Añadir al día».',
          ),
          GuideItem('Añadir al día', 'Lo registra en Calorías.'),
          GuideItem('A la lista', 'Lo añade a una lista de compra.'),
          GuideItem(
            'Registrar compra',
            'Anota una compra: presentación, precio por unidad, unidades y '
                'tienda.',
          ),
          GuideItem(
            'En casa',
            'Cuánto queda (estimado), cuándo se contó, si se acaba y cada '
                'cuánto lo compras. «Contar lo que queda» fija la cantidad en '
                'dos toques y «Gasté uno» resta un envase. Si falta el '
                'contenido del envase o el peso de una unidad, «Indicar» lo '
                'pide.',
          ),
          GuideItem(
            'Menú ⋮ de «En casa»',
            '«Avisar cuando quede poco...» fija un mínimo para que salga en '
                '«Se acaba». «Dejar de seguir» lo oculta de «En casa» (y '
                '«Volver a seguir» lo recupera).',
          ),
          GuideItem(
            'Historial de «En casa»',
            'Compras, lo apuntado en el contador, recuentos, cocinados y '
                'gastos, con lo que sumó o restó cada uno. Puedes borrar un '
                'recuento, un gasto o un cocinado equivocado.',
          ),
          GuideItem(
            'Porciones caseras',
            '«+» añade una («1 diente = 5 g»). Toca una para editarla o '
                'eliminarla.',
          ),
          GuideItem(
            'Presentaciones y códigos',
            '«+» añade una escaneando el código, escribiéndolo o sin código, '
                'con su descripción y contenido neto (g, ml o unidades). Toca '
                'una para editarla o eliminarla.',
          ),
          GuideItem(
            'Precios',
            'Último precio por tienda, resumen de los últimos 3 meses y '
                'precio por kg, litro o unidad. Mantén pulsada una compra para '
                'eliminarla.',
          ),
          GuideItem(
            'Usado en recetas',
            'Las recetas que lo usan; toca una para abrirla.',
          ),
          GuideItem(
            'Alimento de una receta',
            'Su tabla se calcula con los ingredientes («Ver receta» lleva a '
                'ella). No tiene presentaciones ni precios, e «Ingredientes a '
                'la lista» lleva a la compra sus ingredientes.',
          ),
        ],
      ),
      GuideTopic(
        id: 'formulario_alimento',
        titulo: 'Crear o editar un alimento',
        puntos: [
          GuideItem(
            'Nombre y marca',
            'Marca vacía = genérico. No puede haber dos con el mismo nombre y '
                'marca: si ya existe, te ofrece usar el existente.',
          ),
          GuideItem(
            'Es un alimento',
            'Desactívalo para limpieza, higiene u hogar: no tendrá tabla '
                'nutricional. La app lo propone según el nombre.',
          ),
          GuideItem(
            'Sin tabla nutricional',
            'Actívalo si el envase no trae tabla (hierbas secas, especias...): '
                'no pide los datos, no queda pendiente, no se registra en el '
                'día y no cuenta en el cálculo de las recetas. Desactívalo si '
                'encuentras sus datos. También está al completar un pendiente.',
          ),
          GuideItem('Categoría', 'Se sugiere por el nombre; puedes cambiarla.'),
          GuideItem(
            'Se mide en',
            'g o ml: la tabla es por 100 g o por 100 ml.',
          ),
          GuideItem(
            'Tabla nutricional',
            'kcal, grasas, saturadas, carbohidratos, azúcares, fibra, '
                'proteínas y sal. Vacío = desconocido (no es 0). Si faltan '
                'esenciales puedes guardar igualmente: quedará pendiente.',
          ),
          GuideItem(
            'Leer la etiqueta con la cámara',
            'Haz una foto (o elígela de la galería) de la tabla nutricional, '
                'revisa los valores leídos (los dudosos llevan ⚠) y pulsa '
                '«Usar estos valores». Nunca se guardan sin tu confirmación.',
          ),
          GuideItem(
            'Presentación y código de barras',
            'Opcional al crear: código (avisa si el dígito de control no '
                'cuadra), descripción y contenido.',
          ),
          GuideItem('Notas', 'Texto libre.'),
        ],
      ),
    ],
  ),

  // ---------------------------------------------------------------------------
  GuideSection(
    id: 'recetas',
    titulo: 'Recetas',
    icono: Icons.menu_book_outlined,
    intro:
        'Tus recetas, calculadas con tus alimentos, para cocinar, hacer la '
        'compra y registrarlas en el día.',
    temas: [
      GuideTopic(
        id: 'mis_recetas',
        titulo: 'Mis recetas',
        puntos: [
          GuideItem(
            'Por nombre',
            'Busca por nombre o categoría, ordena (Favoritas primero, Hace más '
                'tiempo que no la preparas, Preparadas hace poco) y filtra por '
                'categoría.',
          ),
          GuideItem(
            'Lo que tengo',
            'Escribe los ingredientes que tienes, separados por comas: verás '
                'qué recetas puedes hacer y qué te falta. «Tengo sal, aceite, '
                'agua y pimienta» los da por supuestos; «Solo las que puedo '
                'hacer» oculta el resto.',
          ),
          GuideItem(
            'Sugiéreme algo (bombilla)',
            'Propone una receta al azar, con más peso para las favoritas y las '
                'que hace tiempo que no preparas. «Otra» propone otra; «Ver '
                'receta» la abre.',
          ),
          GuideItem('Nueva receta', 'Abre el formulario de receta.'),
          GuideItem(
            'Menú ⋮',
            'Pegar texto de una receta, Importar desde archivo (.txt, .csv o '
                '.json), Ver plantilla (el formato para escribirlas; se puede '
                'copiar o guardar) y Exportar todas (un archivo .txt con todas '
                'tus recetas que se puede volver a importar).',
          ),
        ],
      ),
      GuideTopic(
        id: 'detalle_receta',
        titulo: 'Detalle de una receta',
        puntos: [
          GuideItem(
            'Estrella y lápiz',
            'Marcar como favorita y editar la receta.',
          ),
          GuideItem(
            'Menú ⋮',
            'La he preparado hoy (cuenta para las ideas y anota en «En casa»), '
                'Vincular '
                'ingredientes, Copiar como texto (para WhatsApp o un correo) y '
                'Eliminar (su alimento se conserva).',
          ),
          GuideItem(
            'Nutrición',
            'Total, por 100 g y por porción. Si es aproximada, lista lo que '
                'falta con su botón: Vincular, Cantidad, Añadir peso o '
                'Completar. «Registrar en el día» la apunta en Calorías.',
          ),
          GuideItem(
            'Ignorar',
            'En lo que falta, deja fuera del cálculo un ingrediente que no '
                'aporta o que no vas a vincular (sal, agua, hojas para '
                'envolver, onoto): no suma calorías y la receta deja de pedir '
                'que lo vincules. Sigue en la receta, en el modo cocina y en '
                'la lista de compra, con la marca «Ignorado en el cálculo».',
          ),
          GuideItem(
            'Sin tabla nutricional: no cuenta',
            'El alimento de esa línea está marcado sin tabla (romero seco, '
                'especias...): queda fuera del cálculo como uno ignorado, sin '
                'necesidad de ignorarlo ni de indicar la cantidad.',
          ),
          GuideItem(
            '¿Para cuántas raciones?',
            'El recuadro resaltado de arriba escala la receta solo para verla: '
                '«−» y «+», o toca el número para escribir las raciones (si la '
                'receta no indica raciones, multiplica: ×½, ×2...). «Original» '
                'vuelve a la receta tal cual. Lo usan los ingredientes, el modo '
                'cocina, la lista de compra y el peso final; la receta guardada '
                'no cambia.',
          ),
          GuideItem(
            'Guardar como receta nueva',
            'Aparece con una escala distinta de la original: guarda una receta '
                'aparte con esas cantidades (por ejemplo «Nombre (1 ración)»). '
                'La original no cambia.',
          ),
          GuideItem(
            'Tocar un ingrediente',
            'Cambia su alimento, cantidad o nota, o lo vincula si está por '
                'vincular.',
          ),
          GuideItem(
            'La he preparado hoy',
            'Ofrece anotar en «En casa» lo gastado de cada ingrediente (con la '
                'escala que estés viendo) y el plato que queda, con su peso '
                'final. Toca una cantidad para cambiarla, desmarca lo que no '
                'gastaste o elige «Ahora no». El aviso permite «Deshacer».',
          ),
          GuideItem(
            'Añadir a la lista de compra',
            'Marca qué necesitas y elige la lista: cada ingrediente entra con '
                'su cantidad (escalada) como mínimo y el envase que la cubre. '
                'Lo que tienes en casa de sobra sale sin marcar («En casa: ... '
                '· suficiente»).',
          ),
          GuideItem(
            'Ingredientes repetidos',
            'Si la receta nombra un ingrediente varias veces («3 tazas de '
                'aceite (para la masa)», «6 tazas de aceite, para el '
                'sofrito» y «aceite para freír»), en la lista queda uno solo '
                'con la suma. Las '
                'medidas de cocina pasan a las de la tienda (aproximadas): '
                'taza y vaso 250 ml, cucharada 15 ml, cucharadita 5 ml, onza '
                '28 g, libra 454 g y galón 3,8 L. Lo demás (dientes, pizcas, '
                'latas, hojas...) se suma tal cual: «5 dientes». La receta no '
                'cambia, y se suma también a lo que ya estaba en la lista '
                'salvo que lo hayas escrito a mano.',
          ),
          GuideItem(
            'Cocinar',
            'Pregunta primero cuántas raciones vas a preparar (parte de las '
                'que estés viendo), después el recipiente y abre el modo '
                'cocina con esas cantidades.',
          ),
        ],
      ),
      GuideTopic(
        id: 'formulario_receta',
        titulo: 'Crear o editar una receta',
        puntos: [
          GuideItem(
            'Nombre, categoría, porciones y tiempo',
            'El nombre no se puede repetir.',
          ),
          GuideItem(
            'Añadir ingrediente',
            'Busca, escanea o crea el alimento e indica la cantidad en g/ml o '
                'en una porción («2 dientes»; si la porción no existe, la '
                'creas con su peso), una nota («picada»), si es opcional (no '
                'cuenta para calorías ni faltantes) y si se ignora en el '
                'cálculo (se usa, pero no suma ni pide datos). El texto se '
                'escribe solo.',
          ),
          GuideItem(
            'Pegar lista',
            'Pega varios ingredientes, uno por línea; después se vinculan.',
          ),
          GuideItem(
            'Líneas «Por vincular» (naranja)',
            'Texto sin alimento. «Buscar» elige su alimento; «Vincular '
                'automáticamente» revisa propuestas para todas. No impiden '
                'guardar, pero la receta queda aproximada.',
          ),
          GuideItem(
            'Ignorar en el cálculo',
            'Desde el menú ⋮ de la línea: para la sal, el agua, las hojas '
                'para envolver o lo que no aporta calorías. Deja de estar «por '
                'vincular» y no suma; «Contar en el cálculo» lo deshace.',
          ),
          GuideItem(
            'Ordenar y quitar',
            'Arrastra el asa para reordenar; «Quitar», en el menú ⋮ de la '
                'línea, la elimina.',
          ),
          GuideItem(
            'Preparación y notas',
            'Un paso por línea en la preparación.',
          ),
          GuideItem(
            'Peso final ya cocinado',
            'Sin la olla. El botón de báscula del campo abre el diálogo para '
                'descontarla.',
          ),
          GuideItem(
            'Cambiar las porciones',
            'Al guardar con otro número, pregunta: «Ajustar cantidades» '
                '(multiplica ingredientes y peso final), «Solo cambiar el '
                'número» (los mismos ingredientes repartidos entre más o menos '
                'porciones) o «Cancelar».',
          ),
        ],
      ),
      GuideTopic(
        id: 'vincular',
        titulo: 'Vincular ingredientes',
        puntos: [
          GuideItem(
            'Propuestas',
            'Para cada línea por vincular propone el alimento que mejor encaja '
                'y la cantidad leída. Marca las correctas, toca una para elegir '
                'otro alimento y pulsa «Vincular».',
          ),
          GuideItem(
            'Ignorar',
            'Para las líneas que no cuentan (sal, agua, hojas para envolver): '
                'quedan fuera del cálculo y no se vuelven a proponer. '
                '«Contar» lo deshace antes de guardar.',
          ),
          GuideItem(
            'Revisa antes de aceptar',
            'La propuesta se basa solo en el nombre y puede equivocarse: '
                'comprueba que el alimento es el que usas.',
          ),
        ],
      ),
      GuideTopic(
        id: 'peso_final',
        titulo: 'Peso final',
        puntos: [
          GuideItem(
            'Para qué',
            'Con el peso de la preparación terminada, la tabla por 100 g es '
                'exacta (cuenta el agua que se evapora o se absorbe).',
          ),
          GuideItem(
            'Introducir / Añadir peso',
            'Desde la tarjeta de nutrición, desde el formulario o al terminar '
                'el modo cocina.',
          ),
          GuideItem(
            'En la olla / Sin olla',
            'Pesa con la olla y elige cuál es: se descuenta su peso. «Guardar '
                'olla» guarda una nueva; mantén pulsada una olla para borrarla.',
          ),
          GuideItem('Quitar peso', 'La tabla vuelve a ser aproximada.'),
          GuideItem(
            'Receta escalada',
            'Si la cocinaste a otra escala, el peso se guarda referido a la '
                'receta original. Guardar el peso la marca como preparada hoy.',
          ),
        ],
      ),
      GuideTopic(
        id: 'modo_cocina',
        titulo: 'Modo cocina',
        puntos: [
          GuideItem(
            '¿Cuántas raciones?',
            'Es lo primero al pulsar «Cocinar»: si vas a cocinar para más o '
                'menos personas, cambia el número y las cantidades se ajustan. '
                'La receta guardada no cambia y, al volver, sigue con esas '
                'raciones.',
          ),
          GuideItem(
            'Recipiente',
            'Después eliges en qué recipiente guardado vas a cocinar, pesas '
                'uno nuevo o ninguno; al final se descuenta solo.',
          ),
          GuideItem(
            'Datos que faltan',
            'Recuerda qué ingredientes necesitan datos, para completarlos con '
                'el envase en la mano.',
          ),
          GuideItem(
            'Ingredientes y pasos',
            'En grande, paso a paso, con las cantidades de la escala elegida.',
          ),
          GuideItem(
            '¡Listo! · Pesar la preparación',
            'Al terminar, pésala recién hecha para que la tabla sea exacta. '
                'Después ofrece anotar en «En casa» lo gastado y el plato, '
                'como «La he preparado hoy».',
          ),
        ],
      ),
      GuideTopic(
        id: 'importar_recetas',
        titulo: 'Importar recetas',
        puntos: [
          GuideItem(
            'Pegar texto de una receta',
            'Pega una o varias (de WhatsApp o una web), revisa las encontradas '
                'y guarda las que quieras. Las que ya existen por nombre se '
                'omiten.',
          ),
          GuideItem(
            'Importar desde archivo',
            '.txt (formato de la plantilla), .csv o .json.',
          ),
          GuideItem(
            'Formato de texto',
            'RECETA:, CATEGORÍA:, PORCIONES:, TIEMPO:, INGREDIENTES: (uno por '
                'línea, con «- »), PREPARACIÓN: (un paso por línea) y NOTAS:. '
                'Separa recetas con ---. Marca con (opcional) lo prescindible.',
          ),
          GuideItem(
            'Después de importar',
            'Los ingredientes entran por vincular; si importas una sola '
                'receta, se abre directamente su vinculación.',
          ),
        ],
      ),
    ],
  ),

  // ---------------------------------------------------------------------------
  GuideSection(
    id: 'compras',
    titulo: 'Compras',
    icono: Icons.shopping_cart_outlined,
    intro: 'Listas, carrito con precios por tienda e historial de precios.',
    temas: [
      GuideTopic(
        id: 'listas',
        titulo: 'Listas de compra',
        puntos: [
          GuideItem(
            'Nueva lista',
            'Crea una lista; propone el nombre «Compra» con la fecha.',
          ),
          GuideItem(
            'Tocar una lista',
            'La abre. Su menú ⋮ permite Renombrar o Eliminar.',
          ),
          GuideItem(
            'Modo carrito sin lista',
            'Eliges la tienda y escaneas. Se crea una lista «Tienda · fecha» '
                'que se borra sola si sales sin comprar nada.',
          ),
          GuideItem(
            'En casa',
            'La tarjeta de arriba resume lo que hay en casa y cuánto se acaba. '
                'Tócala para verlo.',
          ),
          GuideItem('Historial de precios', 'Abre el historial de precios.'),
        ],
      ),
      GuideTopic(
        id: 'lista',
        titulo: 'Una lista',
        puntos: [
          GuideItem(
            'Añadir artículo',
            'Escribe (por ejemplo «2 L de leche») y pulsa «+», o usa «Añadir '
                'desde mis alimentos» para vincularlo y tener su precio de '
                'referencia.',
          ),
          GuideItem(
            'Tocar un artículo',
            'Lo marca o desmarca como comprado. Al marcarlo aparece unos '
                'segundos «Añadir precio».',
          ),
          GuideItem(
            'Mantener pulsado',
            'Editar artículo: texto, cantidad y alimento vinculado.',
          ),
          GuideItem('Deslizar', 'Borra el artículo.'),
          GuideItem(
            'Precio y Ver alimento',
            'Los botones del artículo registran lo que costó y abren la ficha '
                'del alimento vinculado.',
          ),
          GuideItem(
            'En casa: ...',
            'Bajo cada artículo vinculado sin comprar, cuánto te queda. Tócalo '
                'para contarlo.',
          ),
          GuideItem(
            'Mínimos de recetas',
            '«mín. 750 g → 1 × Paquete 1 kg»: lo que piden tus recetas y el '
                'envase que lo cubre con menos sobrante.',
          ),
          GuideItem(
            'Totales',
            'Lo que llevas en el carrito, por tienda y en total, y lo que '
                'falta por comprar (estimado). Toca el total por tienda para '
                'ver cada ticket.',
          ),
          GuideItem(
            'Menú ⋮',
            'Agrupar por pasillos, Ordenar por los pasillos de... una tienda '
                '(o editar el orden), Copiar como texto, Desmarcar todo, '
                'Quitar comprados, Renombrar lista y Eliminar lista.',
          ),
          GuideItem('Modo carrito', 'Empieza a comprar con esta lista.'),
        ],
      ),
      GuideTopic(
        id: 'carrito',
        titulo: 'Modo carrito',
        puntos: [
          GuideItem(
            'Elegir la tienda',
            'Al empezar, o con el chip de arriba («Cambiar de tienda»). Cada '
                'tienda es un ticket aparte.',
          ),
          GuideItem(
            'Escanear cada producto',
            'Al meterlo en el carrito: lo marca en la lista y pide el precio '
                '(propone el último de esa tienda) y las unidades. Si ya lo '
                'llevas, suma unidades.',
          ),
          GuideItem(
            'Producto no registrado',
            'Alta rápida: nombre, si es un alimento, presentación y precio. '
                'Nunca pide la tabla nutricional: queda pendiente para '
                'completarla en casa. O «Es otra presentación de uno que ya '
                'tengo».',
          ),
          GuideItem(
            'No está en la lista',
            '«Añadir aunque no está en la lista» lo mete igualmente.',
          ),
          GuideItem(
            'Tocar un producto del carrito',
            'Cambia precio o unidades, o «Quitar del carrito». Los que no '
                'tienen precio muestran «Sin precio · toca para añadirlo».',
          ),
          GuideItem(
            'Te falta',
            'Lo pendiente de la lista, agrupado por los pasillos de la tienda. '
                'Cada uno dice cuánto queda en casa. Toca uno para meterlo sin '
                'escanear (eligiendo o creando su alimento).',
          ),
          GuideItem(
            'Comprado en otras tiendas',
            'Lo que ya compraste en otra tienda para esta lista.',
          ),
          GuideItem(
            'Terminar compra',
            'Muestra el total de la tienda y avisa de los productos nuevos sin '
                'tabla. Elige Seguir comprando, Mantener la lista o Quitar '
                'comprados.',
          ),
        ],
      ),
      GuideTopic(
        id: 'bascula',
        titulo: 'Etiquetas de báscula (frescos al peso)',
        intro:
            'Las etiquetas de frutería, carnicería o charcutería que empiezan '
            'por 2 llevan el importe o el peso. Se aprenden en el modo carrito, '
            'tienda por tienda.',
        puntos: [
          GuideItem(
            'Primera etiqueta de una tienda',
            'Pregunta si el número es el importe o el peso; la tienda lo '
                'recuerda.',
          ),
          GuideItem(
            'Producto desconocido',
            'Eliges o creas el alimento y la tienda aprende esa etiqueta.',
          ),
          GuideItem(
            'Tienda que marca el peso',
            'El importe se calcula con el último precio por kg de ese '
                'producto en la tienda; la primera vez te lo pide.',
          ),
          GuideItem(
            'Varios paquetes',
            'Del mismo producto se suman en una sola compra.',
          ),
          GuideItem(
            '¿Es el mismo producto?',
            'Si dos bandejas solo difieren en una cifra, pregunta si son el '
                'mismo producto.',
          ),
          GuideItem(
            'En casa',
            'Al registrar una ingesta, una etiqueta ya aprendida se reconoce '
                'en cualquier tienda.',
          ),
        ],
      ),
      GuideTopic(
        id: 'historial',
        titulo: 'Historial de precios',
        puntos: [
          GuideItem(
            'Buscar',
            'Escribe parte del nombre o de la marca del producto; no importan '
                'las tildes ni las mayúsculas. Mientras buscas se oculta el '
                'gasto por categoría. Toca un producto para ver todas sus '
                'compras.',
          ),
          GuideItem(
            'Gasto por categoría',
            'De los últimos 30 días o 3 meses, con el total.',
          ),
          GuideItem(
            'Última compra de cada producto',
            'Desliza a la izquierda o mantén pulsado para borrar esa compra '
                'del historial (el producto se conserva).',
          ),
          GuideItem('Exportar (CSV)', 'Guarda el historial en un archivo.'),
          GuideItem(
            'Qué se guarda',
            'Las compras de los últimos 3 meses y siempre la última de cada '
                'presentación.',
          ),
        ],
      ),
      GuideTopic(
        id: 'en_casa',
        titulo: 'En casa',
        intro:
            'Lo que tienes en casa, estimado. Suma lo que compras con la app y '
            'los platos que cocinas, y resta lo apuntado en Calorías y lo '
            'gastado al cocinar. No será exacto, porque otros cocinan y no '
            'todo se apunta: cuéntalo de vez en cuando, cuesta dos toques.',
        puntos: [
          GuideItem(
            'Se acaba',
            'Arriba, lo que se acabó, lo que queda por debajo de lo habitual '
                'o de tu mínimo, y lo que quizá toque comprar según cada cuánto '
                'lo compras.',
          ),
          GuideItem(
            'Por categorías',
            'El resto, con cuánto queda en envases («1½ paquetes») y si está '
                'contado («Contado hace 2 días») o es una estimación.',
          ),
          GuideItem(
            'Tocar un alimento',
            'Lo cuenta: toca cuántos envases quedan (¼, ½, 1, 2...), las '
                'unidades, «Se acabó» u otra cantidad. El aviso permite '
                '«Deshacer». Un recuento corrige todo lo anterior.',
          ),
          GuideItem(
            'Contar y Contar escaneando',
            'Cuenta algo que aún no aparece, eligiéndolo de tus alimentos o '
                'escaneando su código.',
          ),
          GuideItem(
            'Lo que se acaba, a la lista',
            'Lo añade a una lista de compra; lo que quizá se acaba sale sin '
                'marcar.',
          ),
          GuideItem(
            'Buscar en casa',
            'Por nombre, sin tildes («frijol» encuentra «Frijoles negros»).',
          ),
          GuideItem(
            'Qué aparece',
            'Todo lo que compras con la app, lo que cuentas y los platos que '
                'cocinas. Un plato suma su peso final al cocinarlo y resta lo '
                'que comes de él; sus ingredientes se restan al cocinar, no al '
                'comer.',
          ),
          GuideItem(
            'Contado o estimado',
            'Contado en la última semana es fiable; si no, es una estimación. '
                'Si se gastó más de lo que consta, avisa de que quizá faltan '
                'compras por anotar.',
          ),
          GuideItem(
            'Envases y unidades',
            'Se cuenta en envases de su última presentación comprada, o en '
                'unidades si el envase es de unidades (un cartón de 18 huevos).',
          ),
          GuideItem(
            'Se acabó hace tiempo',
            'Lo agotado hace más de 30 días, plegado al final.',
          ),
        ],
      ),
    ],
  ),

  // ---------------------------------------------------------------------------
  GuideSection(
    id: 'ajustes',
    titulo: 'Ajustes (engranaje)',
    icono: Icons.settings_outlined,
    intro: 'El engranaje ⚙ de cualquier pestaña abre este menú.',
    temas: [
      GuideTopic(
        id: 'guia',
        titulo: 'Guía de uso',
        puntos: [
          GuideItem(
            'Índice',
            'Toca un apartado para ir a él. El botón ↑ vuelve al índice.',
          ),
        ],
      ),
      GuideTopic(
        id: 'datos',
        titulo: 'Datos y respaldos',
        puntos: [
          GuideItem(
            'Exportar repertorio',
            'Archivo .json con tus alimentos (y tus recetas si activas '
                '«Incluir recetas») para pasarlo a otra persona. Nunca incluye '
                'precios, comidas, lo que hay en casa ni ajustes.',
          ),
          GuideItem(
            'Importar',
            'Repertorio (.json), respaldo, alimentos (.tsv) o base de datos '
                'antigua (.db). Un repertorio se fusiona sin duplicar: rellena '
                'lo que falta y, si hay valores distintos, eliges «Conservar '
                'los míos» o «Usar los importados» tras ver una vista previa.',
          ),
          GuideItem(
            'Exportar alimentos (TSV)',
            'Para abrir en Excel u otras hojas de cálculo.',
          ),
          GuideItem(
            'Crear respaldo',
            'Todo: alimentos, recetas, compras, listas, comidas, lo que hay en '
                'casa y ajustes.',
          ),
          GuideItem(
            'Restaurar un respaldo',
            'Con «Importar». Reemplaza todo lo que hay, después de guardar una '
                'copia automática del estado actual.',
          ),
          GuideItem(
            'Añadir frutas y verduras',
            'Incorpora la lista incluida en la app, sin duplicar.',
          ),
          GuideItem(
            'Datos de la versión anterior',
            'Solo aparece si los hay. «Importar» los pasa a la app sin tocar '
                'el archivo original; «Descartar» borra ese archivo y el aviso '
                'no vuelve a salir.',
          ),
        ],
      ),
      GuideTopic(
        id: 'categorias',
        titulo: 'Categorías y pasillos',
        puntos: [
          GuideItem(
            'Orden de los pasillos',
            'Elige «General (todas las tiendas)» o una tienda concreta.',
          ),
          GuideItem(
            'Arrastrar',
            'Ordena las categorías según tu recorrido. Lo usan las listas '
                'agrupadas por pasillos y el «Te falta» del modo carrito.',
          ),
          GuideItem('Usar el general', 'Quita el orden propio de una tienda.'),
          GuideItem('Nueva categoría (+)', 'Crea una categoría.'),
          GuideItem(
            'Tocar una categoría',
            'Renombrar o Eliminar (sus alimentos quedan sin categoría).',
          ),
          GuideItem(
            'También desde una lista',
            'Menú ⋮ → Ordenar por los pasillos de... → Editar el orden de los '
                'pasillos.',
          ),
        ],
      ),
      GuideTopic(
        id: 'recipientes',
        titulo: 'Recipientes de cocina',
        puntos: [
          GuideItem(
            'Nuevo recipiente',
            'Nombre y peso en vacío de una olla o sartén.',
          ),
          GuideItem('Tocar un recipiente', 'Edítalo; la papelera lo borra.'),
          GuideItem(
            'Para qué',
            'Al cocinar eliges el recipiente y, al pesar la preparación, su '
                'peso se descuenta solo.',
          ),
        ],
      ),
      GuideTopic(
        id: 'personales',
        titulo: 'Datos personales',
        puntos: [
          GuideItem(
            'Tus datos',
            'Peso, altura, edad, % de grasa corporal (opcional), sexo, factor '
                'de actividad y objetivo de peso (perder, mantener o ganar, '
                'con su %). Al cambiarlos se recalculan las kcal objetivo.',
          ),
          GuideItem(
            'Cómo se calcula',
            'Con % de grasa: fórmula de Katch-McArdle (el sexo no interviene). '
                'Sin él: Mifflin-St Jeor. Después se multiplica por el factor '
                'de actividad y se aplica el déficit o superávit.',
          ),
          GuideItem(
            'Objetivos',
            'Kcal objetivo (puedes ajustarla a mano), proteínas y grasas en g '
                'por kg de peso. «Tolerancia (%)» se guarda, pero de momento '
                'no cambia ningún cálculo.',
          ),
          GuideItem(
            'Requerimientos calculados',
            'Proteínas, grasas y carbohidratos del día; los carbohidratos son '
                'lo que queda de las kcal.',
          ),
          GuideItem('Aceptar', 'Guarda los cambios.'),
        ],
      ),
      GuideTopic(
        id: 'apariencia',
        titulo: 'Apariencia',
        puntos: [
          GuideItem(
            'Paleta de colores',
            'Violeta, Océano, Esmeralda, Atardecer, Frambuesa o Medianoche. '
                'Cada una se ve en miniatura en claro y en oscuro; al tocarla '
                'cambia el color de toda la app (barras, botones, anillos del '
                'contador...) y queda guardada.',
          ),
          GuideItem(
            'Modo',
            '«Sistema» sigue al ajuste del móvil; «Claro» y «Oscuro» lo fijan. '
                'Todas las paletas tienen las dos versiones.',
          ),
          GuideItem(
            'Colores con significado',
            'Verde (correcto), naranja (pendiente o aviso), azul (información '
                'o aproximado) y rojo (error o exceso) se mantienen en todas '
                'las paletas.',
          ),
        ],
      ),
      GuideTopic(
        id: 'tema',
        titulo: 'Tema oscuro',
        puntos: [
          GuideItem(
            'Tema oscuro',
            'Casilla del menú del engranaje: activa o desactiva el tema '
                'oscuro al momento, con la paleta elegida.',
          ),
        ],
      ),
    ],
  ),
];
