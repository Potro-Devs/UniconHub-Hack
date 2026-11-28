/// Contenido de práctica reproducido de la maqueta entregada. Por validar con docente.
const studentLessons = <Map<String, dynamic>>[
  {
    'title': 'Fracciones',
    'sub': 'Partes iguales de un entero',
    'symbol': '◒',
    'color': 0xFFFAAD9D,
    'steps': [
      {
        'title': 'Un entero',
        'text': 'Esta barra de chocolate es un entero. ¡Está completita!',
        'kind': 'fraction',
        'parts': 1,
        'painted': 1,
      },
      {
        'title': 'Partes iguales',
        'text': 'La partimos en 4 partes del mismo tamaño. Cada parte es un cuarto.',
        'kind': 'fraction',
        'parts': 4,
        'painted': 0,
      },
      {
        'title': 'Un cuarto',
        'text': 'Si tomas 1 de las 4 partes, tomaste 1/4.',
        'kind': 'fraction',
        'parts': 4,
        'painted': 1,
      },
      {
        'title': 'Tres cuartos',
        'text': 'Arriba va cuántas partes tomas. Abajo, en cuántas partes iguales se partió.',
        'kind': 'fraction',
        'parts': 4,
        'painted': 3,
      },
    ],
  },
  {
    'title': 'Multiplicación',
    'sub': 'Grupos iguales',
    'symbol': '×',
    'color': 0xFFFFF1CC,
    'steps': [
      {
        'title': 'Un grupo',
        'text': 'Aquí hay un plato con 4 galletas.',
        'kind': 'groups',
        'groups': 1,
        'each': 4,
        'equation': '4',
      },
      {
        'title': 'Grupos iguales',
        'text': 'Ahora hay 3 platos con 4 galletas cada uno.',
        'kind': 'groups',
        'groups': 3,
        'each': 4,
        'equation': '4 + 4 + 4',
      },
      {
        'title': 'Multiplicar',
        'text': '3 grupos de 4 se escribe 3 × 4. ¡Es una forma corta de sumar!',
        'kind': 'groups',
        'groups': 3,
        'each': 4,
        'equation': '3 × 4 = 12',
      },
    ],
  },
  {
    'title': 'Valor posicional',
    'sub': 'Unidades, decenas y centenas',
    'symbol': '123',
    'color': 0xFFFFE49A,
    'steps': [
      {
        'title': 'Unidades',
        'text': 'Cada cubito es una unidad. Aquí hay 3.',
        'kind': 'blocks',
        'counts': [0, 0, 3],
        'number': 3,
      },
      {
        'title': 'Decenas',
        'text':
            'Una barra junta 10 unidades: es una decena. Aquí hay 2 decenas.',
        'kind': 'blocks',
        'counts': [0, 2, 3],
        'number': 23,
      },
      {
        'title': 'Centenas',
        'text': 'Un cuadro junta 10 decenas: es una centena. ¡Ya formamos 123!',
        'kind': 'blocks',
        'counts': [1, 2, 3],
        'number': 123,
      },
    ],
  },
  {
    'title': 'Comprensión lectora',
    'sub': 'Encuentra las ideas del texto',
    'symbol': 'Aa',
    'color': 0xFFD0F0E8,
    'steps': [
      {
        'title': 'Lee con calma',
        'text': 'Primero lee todo el texto. Si quieres, léelo dos veces.',
        'kind': 'reading',
        'mark': false,
      },
      {
        'title': 'Busca las pistas',
        'text': 'Pregúntate: ¿de quién habla?, ¿qué hace?, ¿dónde está?',
        'kind': 'reading',
        'mark': true,
      },
      {
        'title': 'Responde',
        'text': 'Ahora ya sabes: el ajolote vive en los canales de Xochimilco.',
        'kind': 'reading',
        'mark': true,
      },
    ],
  },
];

const studentQuestions = <Map<String, dynamic>>[
  {
    'prompt':
        'Hay 3 platos con 4 galletas cada uno. ¿Cuántas galletas hay en total?',
    'groups': 3,
    'each': 4,
    'options': ['7', '12', '34', '10'],
    'hints': [
      'Cuenta las galletas de un plato.',
      'Observa cuántos platos iguales hay. Puedes sumar sus cantidades.',
      'Ejemplo parecido: 2 platos con 3 galletas tienen 3 + 3 galletas.',
    ],
  },
  {
    'prompt': '¿Qué multiplicación muestra 5 grupos de 2?',
    'groups': 5,
    'each': 2,
    'options': ['5 × 2', '5 + 2', '2 + 2', '5 × 5'],
    'hints': [
      'Observa cuántos puntos tiene un grupo.',
      'Una multiplicación representa grupos iguales.',
      'Ejemplo parecido: 3 grupos de 4 se escribe 3 × 4.',
    ],
  },
  {
    'prompt':
        'Ana tiene 4 bolsas con 3 canicas en cada una. ¿Cuántas canicas tiene?',
    'groups': 4,
    'each': 3,
    'options': ['12', '7', '43', '15'],
    'hints': [
      'Observa cuántas canicas hay en una bolsa.',
      'Puedes sumar la cantidad de cada bolsa.',
      'Ejemplo parecido: 2 bolsas con 5 canicas se representan con 5 + 5.',
    ],
  },
  {
    'prompt': '¿Cuánto es 6 × 2?',
    'groups': 2,
    'each': 6,
    'options': ['8', '12', '62', '4'],
    'hints': [
      'Una multiplicación representa grupos iguales.',
      'Puedes sumar dos grupos de seis objetos.',
      'Ejemplo parecido: 4 × 3 puede representarse con 3 grupos de 4.',
    ],
  },
];

const studentGames = <Map<String, dynamic>>[
  {
    'id': 'fractions',
    'verb': 'Pinta y descubre',
    'title': 'Pinta fracciones',
    'description': 'Pinta partes iguales para formar la fracción que se pide.',
    'symbol': '◒',
    'color': 0xFFFAAD9D,
    'rounds': [
      {'parts': 4, 'target': 3},
      {'parts': 2, 'target': 1},
      {'parts': 8, 'target': 5},
    ],
  },
  {
    'id': 'multiplication',
    'verb': 'Forma y reparte',
    'title': 'Grupos iguales',
    'description':
        'Reparte fichas en canastas para descubrir la multiplicación.',
    'symbol': '×',
    'color': 0xFFFFF1CC,
    'rounds': [
      {'groups': 3, 'each': 4},
      {'groups': 2, 'each': 5},
      {'groups': 4, 'each': 3},
    ],
  },
  {
    'id': 'place_value',
    'verb': 'Construye y explora',
    'title': 'Construye números',
    'description': 'Usa centenas, decenas y unidades para formar números.',
    'symbol': '123',
    'color': 0xFFD0F0E8,
    'rounds': [
      {'number': 234},
      {'number': 152},
      {'number': 308},
    ],
  },
];

const studentFacts = <String>[
  'Los ajolotes viven en los canales de Xochimilco, en la Ciudad de México.',
  'Las «plumitas» de su cabeza son branquias: con ellas respira bajo el agua.',
  '¡Pueden volver a crecer una patita! A eso se le llama regenerar.',
  'Son anfibios, como las ranas, pero se quedan en el agua toda su vida.',
  'Cuidar que el agua esté limpia ayuda a que los ajolotes sigan existiendo.',
];
