import 'dart:math' as math;

/// Formules des capsules, sans dessin ni état, pour être vérifiées par des tests.

/// Avancement adouci de 0 à 1 quand [t] va de [from] à [to].
double ease(double t, double from, double to) {
  final u = ((t - from) / (to - from)).clamp(0.0, 1.0);
  return u * u * (3 - 2 * u);
}

double mix(double a, double b, double u) => a + (b - a) * u;

/// Nombre écrit à la française, avec un vrai signe moins.
String fr(double value, [int digits = 2]) {
  final zero = value.abs() < .5 * math.pow(10, -digits);
  return (zero ? 0.0 : value)
      .toStringAsFixed(digits)
      .replaceAll('.', ',')
      .replaceAll('-', '−');
}

/// Solution de coefficient × x + constant = total.
double linearSolution(double coefficient, double constant, double total) =>
    (total - constant) / coefficient;

double hypotenuse(double a, double b) => math.sqrt(a * a + b * b);

/// Aire laissée libre par quatre triangles rectangles dans le carré de côté a + b.
double pythagorasFreeArea(double a, double b) =>
    (a + b) * (a + b) - 4 * (a * b / 2);

/// Longueur correspondante dans une configuration de Thalès.
double thales(double side, double part, double whole) => side * part / whole;

double ohmCurrent(double volts, double ohms) => volts / ohms;
double ohmPower(double volts, double ohms) => volts * volts / ohms;

/// Vergence en dioptries pour une distance focale en centimètres.
double vergence(double focalCm) => 100 / focalCm;

/// Image d’un objet réel par une lentille mince convergente. Les distances sont
/// positives. Une distance image négative signale une image virtuelle.
({double distance, double magnification}) lensImage(
    double focal, double object) {
  final distance = focal * object / (object - focal);
  return (distance: distance, magnification: -distance / object);
}

/// pH du mélange d’un monoacide fort et d’une base forte, à 25 °C.
double titrationPh(double ca, double va, double cb, double vb) {
  final excess = (ca * va - cb * vb) / (va + vb);
  final root = math.sqrt(excess * excess + 4e-14);
  // Cette écriture évite la perte de précision quand la base est en excès.
  final h = excess >= 0 ? (excess + root) / 2 : 2e-14 / (root - excess);
  return -math.log(h) / math.ln10;
}

double acidConcentration(double cb, double equivalence, double va) =>
    cb * equivalence / va;

/// Bord supérieur du panneau étudié dans le cours.
double panelEdge(double x) => 2 * x + 1;

/// Somme des rectangles posés à gauche sous [f].
double leftRectangles(double Function(double) f, double a, double b, int n) {
  final h = (b - a) / n;
  double sum = 0;
  for (int i = 0; i < n; i++) {
    sum += f(a + i * h) * h;
  }
  return sum;
}

double springPeriod(double mass, double stiffness) =>
    2 * math.pi * math.sqrt(mass / stiffness);

/// Position d’un mobile lâché sans vitesse à l’abscisse [amplitude].
double springPosition(
        double amplitude, double mass, double stiffness, double time) =>
    amplitude * math.cos(math.sqrt(stiffness / mass) * time);

double geometricTerm(double first, double ratio, int rank) =>
    first * math.pow(ratio, rank);

/// Rapport entre la taille dessinée et la taille au premier plan.
double perspectiveScale(double eye, double depth) => eye / (eye + depth);
