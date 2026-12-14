/// Population references for healthy adults; not measured meal intake or
/// recommendations to take supplements.
class NutritionReferences {
  static const fiberGrams = 25;
  static const fruitVegetablesGrams = 400;
  static double proteinGrams(double weightKg) => weightKg * 0.83;
  static int ironMg(String gender, {bool postmenopausal = false}) =>
      gender == 'female' && !postmenopausal ? 16 : 11;

  /// Includes food AND all beverages, at moderate activity/temperature.
  static int totalWaterMl(String gender) => gender == 'female' ? 2000 : 2500;

  /// Editable beverage estimate. 80% is an app assumption, NOT an official
  /// EFSA beverage requirement. The UI explains the difference.
  static int initialDrinkGoalMl(String gender) =>
      (totalWaterMl(gender) * 0.8).round();
  static const sources = <String, String>{
    'TDEECalculator — calculation methods':
    'https://tdeecalculator.net/about.php',
    'Mifflin–St Jeor (1990)': 'https://pubmed.ncbi.nlm.nih.gov/2305711/',
    'EFSA — protein': 'https://www.efsa.europa.eu/en/press/news/120209',
    'EFSA — iron': 'https://doi.org/10.2903/j.efsa.2015.4254',
    'EFSA — water': 'https://doi.org/10.2903/j.efsa.2010.1459',
    'EFSA — reference values':
    'https://www.efsa.europa.eu/en/topics/topic/dietary-reference-values',
    'WHO — healthy diet':
    'https://www.who.int/news-room/fact-sheets/detail/healthy-diet',
  };
}
