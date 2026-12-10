import 'storyboard_models.dart';

class SampleProblemEntry {
  const SampleProblemEntry({
    required this.id,
    required this.problemText,
    required this.storyboard,
  });

  final String id;
  final String problemText;
  final SigmathStoryboard storyboard;
}

abstract final class SampleStoryboards {
  static final List<SampleProblemEntry> all = [
    _quadraticSample,
    _trigonometrySample,
    _pythagorasSample,
    _inequalitySample,
  ];

  static const _quadraticSample = SampleProblemEntry(
    id: 'demo_quadratic_01',
    problemText: 'Tentukan akar-akar dan grafik dari x² - 5x + 6 = 0',
    storyboard: SigmathStoryboard(
      version: 1,
      title: 'Persamaan & Grafik Kuadrat',
      topic: MathTopic.algebra,
      language: 'id',
      layout: StoryboardLayout.splitVisualEquation,
      scenes: [
        StoryboardScene(
          id: 's1',
          title: 'Bentuk Persamaan & Kurva',
          narrationSpoken:
              'Pertama, kita tulis persamaan kuadrat x kuadrat dikurangi lima x ditambah enam sama dengan nol, beserta kurva parabolanya.',
          displayCaption: 'Persamaan awal: x² - 5x + 6 = 0',
          actions: [
            StoryboardAction(
              type: 'show_equation',
              params: {
                'id': 'eq1',
                'latex': r'x^2 - 5x + 6 = 0',
                'accent': 'white',
              },
            ),
            StoryboardAction(
              type: 'draw_axes',
              params: {
                'xRange': [-1, 6],
                'yRange': [-2, 8],
              },
            ),
            StoryboardAction(
              type: 'plot_function',
              params: {
                'id': 'parabola',
                'expr': 'x^2 - 5*x + 6',
                'color': '#00FAD9',
                'label': 'y = x² - 5x + 6',
              },
            ),
          ],
        ),
        StoryboardScene(
          id: 's2',
          title: 'Faktorkan Persamaan',
          narrationSpoken:
              'Kita cari dua bilangan yang jika dikalikan menghasilkan enam dan jika dijumlahkan menghasilkan minus lima, yaitu minus dua dan minus tiga.',
          displayCaption: 'Cari p + q = -5 dan p × q = 6 → (-2, -3)',
          actions: [
            StoryboardAction(
              type: 'transform_equation',
              params: {
                'fromId': 'eq1',
                'id': 'eq2',
                'latex': r'(x - 2)(x - 3) = 0',
                'accent': 'coral',
              },
            ),
            StoryboardAction(
              type: 'step_note',
              params: {
                'text': '(-2) + (-3) = -5   dan   (-2) × (-3) = 6',
              },
            ),
          ],
        ),
        StoryboardScene(
          id: 's3',
          title: 'Titik Potong Sumbu X',
          narrationSpoken:
              'Dengan menyamakan masing-masing faktor ke nol, kita peroleh x sama dengan dua dan x sama dengan tiga sebagai titik potong kurva pada sumbu x.',
          displayCaption: 'Akar persamaan adalah x₁ = 2 dan x₂ = 3',
          actions: [
            StoryboardAction(
              type: 'show_equation',
              params: {
                'id': 'eq3',
                'latex': r'x - 2 = 0 \;\;\text{atau}\;\; x - 3 = 0',
                'accent': 'purple',
              },
            ),
            StoryboardAction(
              type: 'plot_point',
              params: {
                'x': 2,
                'y': 0,
                'label': '(2, 0)',
                'color': '#FF7966',
              },
            ),
            StoryboardAction(
              type: 'plot_point',
              params: {
                'x': 3,
                'y': 0,
                'label': '(3, 0)',
                'color': '#FF7966',
              },
            ),
            StoryboardAction(
              type: 'final_answer',
              params: {
                'latex': r'x = 2 \;\;\text{atau}\;\; x = 3',
              },
            ),
          ],
        ),
      ],
    ),
  );

  static const _trigonometrySample = SampleProblemEntry(
    id: 'demo_trig_02',
    problemText: 'Gambarkan grafik fungsi y = 2 sin(x) pada interval [0, 2π]',
    storyboard: SigmathStoryboard(
      version: 1,
      title: 'Grafik Gelombang y = 2 sin(x)',
      topic: MathTopic.trigonometry,
      language: 'id',
      layout: StoryboardLayout.splitVisualEquation,
      scenes: [
        StoryboardScene(
          id: 's1',
          title: 'Identifikasi Amplitudo',
          narrationSpoken:
              'Untuk fungsi y sama dengan dua sinus x, koefisien dua di depan sinus menunjukkan amplitudo gelombang sebesar dua satuan.',
          displayCaption: 'Amplitudo A = 2, Periode T = 2π',
          actions: [
            StoryboardAction(
              type: 'show_equation',
              params: {
                'id': 'trig1',
                'latex': r'y = 2\sin(x),\quad A = 2,\quad T = 2\pi',
                'accent': 'coral',
              },
            ),
            StoryboardAction(
              type: 'draw_axes',
              params: {
                'xRange': [-0.5, 6.8],
                'yRange': [-2.8, 2.8],
              },
            ),
          ],
        ),
        StoryboardScene(
          id: 's2',
          title: 'Kurva Sinus & Titik Puncak',
          narrationSpoken:
              'Kurva dimulai dari nol, mencapai puncak dua pada setengah pi, kembali ke nol di pi, lalu mencapai lembah minus dua di tiga per dua pi.',
          displayCaption: 'Plot kurva 2 sin(x) beserta titik puncak dan lembah',
          actions: [
            StoryboardAction(
              type: 'plot_function',
              params: {
                'id': 'sinwave',
                'expr': '2*sin(x)',
                'color': '#00FAD9',
                'label': 'y = 2 sin(x)',
              },
            ),
            StoryboardAction(
              type: 'plot_point',
              params: {
                'x': 1.5708,
                'y': 2,
                'label': '(π/2, 2)',
                'color': '#FF7966',
              },
            ),
            StoryboardAction(
              type: 'plot_point',
              params: {
                'x': 4.7124,
                'y': -2,
                'label': '(3π/2, -2)',
                'color': '#AD7BFF',
              },
            ),
            StoryboardAction(
              type: 'final_answer',
              params: {
                'latex': r'y_{\max} = 2,\quad y_{\min} = -2',
              },
            ),
          ],
        ),
      ],
    ),
  );

  static const _pythagorasSample = SampleProblemEntry(
    id: 'demo_geom_03',
    problemText:
        'Segitiga siku-siku memiliki sisi tegak a = 3 cm dan b = 4 cm. Hitung sisi miring c!',
    storyboard: SigmathStoryboard(
      version: 1,
      title: 'Teorema Pythagoras (3-4-5)',
      topic: MathTopic.geometry2d,
      language: 'id',
      layout: StoryboardLayout.splitVisualEquation,
      scenes: [
        StoryboardScene(
          id: 's1',
          title: 'Visualisasi Segitiga Siku-siku',
          narrationSpoken:
              'Kita gambarkan segitiga siku-siku A B C dengan alas empat satuan dan tinggi tiga satuan, siku-siku di titik A.',
          displayCaption: 'Segitiga siku-siku dengan alas 4 dan tinggi 3',
          actions: [
            StoryboardAction(
              type: 'draw_polygon',
              params: {
                'points': [
                  {'x': 1, 'y': 1, 'label': 'A'},
                  {'x': 5, 'y': 1, 'label': 'B'},
                  {'x': 1, 'y': 4, 'label': 'C'},
                ],
                'color': '#00FAD9',
              },
            ),
            StoryboardAction(
              type: 'mark_angle',
              params: {
                'vertex': {'x': 1, 'y': 1},
                'rightAngle': true,
                'color': '#FF7966',
              },
            ),
            StoryboardAction(
              type: 'label_side',
              params: {
                'from': {'x': 1, 'y': 1},
                'to': {'x': 5, 'y': 1},
                'label': 'b = 4',
                'offset': [0, 18],
              },
            ),
            StoryboardAction(
              type: 'label_side',
              params: {
                'from': {'x': 1, 'y': 1},
                'to': {'x': 1, 'y': 4},
                'label': 'a = 3',
                'offset': [-26, 0],
              },
            ),
            StoryboardAction(
              type: 'label_side',
              params: {
                'from': {'x': 5, 'y': 1},
                'to': {'x': 1, 'y': 4},
                'label': 'c = ?',
                'offset': [16, -12],
              },
            ),
          ],
        ),
        StoryboardScene(
          id: 's2',
          title: 'Hitung Hipotenusa c',
          narrationSpoken:
              'Menurut teorema Pythagoras, c kuadrat sama dengan tiga kuadrat ditambah empat kuadrat, yaitu sembilan ditambah enam belas sama dengan dua puluh lima. Akar dua puluh lima adalah lima.',
          displayCaption: 'c = √(3² + 4²) = √25 = 5 cm',
          actions: [
            StoryboardAction(
              type: 'show_equation',
              params: {
                'id': 'py1',
                'latex': r'c^2 = a^2 + b^2 = 3^2 + 4^2',
                'accent': 'white',
              },
            ),
            StoryboardAction(
              type: 'transform_equation',
              params: {
                'fromId': 'py1',
                'id': 'py2',
                'latex': r'c^2 = 9 + 16 = 25',
                'accent': 'coral',
              },
            ),
            StoryboardAction(
              type: 'final_answer',
              params: {
                'latex': r'c = \sqrt{25} = 5\text{ cm}',
              },
            ),
          ],
        ),
      ],
    ),
  );

  static const _inequalitySample = SampleProblemEntry(
    id: 'demo_ineq_04',
    problemText: 'Selesaikan pertidaksamaan 2x - 4 > 2 pada garis bilangan',
    storyboard: SigmathStoryboard(
      version: 1,
      title: 'Pertidaksamaan & Garis Bilangan',
      topic: MathTopic.inequalities,
      language: 'id',
      layout: StoryboardLayout.splitVisualEquation,
      scenes: [
        StoryboardScene(
          id: 's1',
          title: 'Isolasi Variabel x',
          narrationSpoken:
              'Tambahkan empat ke kedua ruas pertidaksamaan dua x dikurangi empat lebih besar dari dua, sehingga diperoleh dua x lebih besar dari enam.',
          displayCaption: 'Tambahkan 4 pada kedua ruas',
          actions: [
            StoryboardAction(
              type: 'show_equation',
              params: {
                'id': 'in1',
                'latex': r'2x - 4 > 2',
                'accent': 'white',
              },
            ),
            StoryboardAction(
              type: 'transform_equation',
              params: {
                'fromId': 'in1',
                'id': 'in2',
                'latex': r'2x > 6',
                'accent': 'coral',
              },
            ),
          ],
        ),
        StoryboardScene(
          id: 's2',
          title: 'Himpunan Penyelesaian',
          narrationSpoken:
              'Bagi kedua ruas dengan dua, didapat x lebih besar dari tiga. Pada garis bilangan, titik tiga diberi bulatan kosong karena tanda lebih besar tanpa sama dengan, mengarah ke kanan.',
          displayCaption: 'x > 3 dengan bulatan kosong ke arah kanan',
          actions: [
            StoryboardAction(
              type: 'show_equation',
              params: {
                'id': 'in3',
                'latex': r'x > \frac{6}{2} \implies x > 3',
                'accent': 'cyan',
              },
            ),
            StoryboardAction(
              type: 'number_line',
              params: {
                'min': -1,
                'max': 7,
                'intervals': [
                  {
                    'from': 3,
                    'to': null,
                    'inclusiveFrom': false,
                    'color': '#00FAD9',
                    'label': 'x > 3',
                  },
                ],
              },
            ),
            StoryboardAction(
              type: 'final_answer',
              params: {
                'latex': r'\{x \mid x > 3,\; x \in \mathbb{R}\}',
              },
            ),
          ],
        ),
      ],
    ),
  );
}
