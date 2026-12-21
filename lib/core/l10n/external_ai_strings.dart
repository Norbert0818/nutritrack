import 'dart:convert';
import 'account_strings.dart';
import '../../data/models/external_meal.dart';

String externalAiPrompt(
    String lang, {
      required String date,
      required String slot,
      String bridge = '',
    }) {
  String t(String en, String hu, String ro) => accountText(lang, en, hu, ro);
  final base = ExternalMeal.bridgeBase(bridge);
  final link = base == null ? 'nutritrack://log-meal?' : '$base#';
  final sample = ExternalMeal(
    name: t('Chicken with rice', 'Csirke rizzsel', 'Pui cu orez'),
    kcal: 650,
    protein: 42,
    carbs: 70,
    fat: 22,
    fiber: 6,
    assumptions: t(
      'One plate, including cooking oil.',
      'Egy tányér étel, a sütéshez használt olajjal együtt.',
      'O farfurie, inclusiv uleiul folosit.',
    ),
    date: date,
    slot: slot,
  );
  return '''${t('Help me record a meal in NutriTrack. I will attach a food photo. Reply in English.', 'Segíts rögzíteni egy étkezést a NutriTrack appban. Ételfotót fogok csatolni. Magyarul válaszolj.', 'Ajută-mă să înregistrez o masă în NutriTrack. Voi atașa o fotografie cu mâncare. Răspunde în română.')}

${t('Identify the visible foods. Estimate portions from visual clues (plate size, cutlery, hands), and state your assumptions, including oil and sauces if likely. Estimate TOTAL meal calories (kcal), protein, carbohydrates, fat and fiber (grams). Round to whole nonnegative numbers. These are estimates, not measured amounts. If a main ingredient is unclear, choose the most likely one and set confidence to low.', 'Azonosítsd a látható ételeket. Becsüld meg az adagokat a tányér, evőeszköz vagy kéz mérete alapján. Írd le a feltételezéseidet; az olajat és a szószt is vedd figyelembe, ha valószínű. Az EGÉSZ étkezés kalóriáját (kcal), fehérjéjét, szénhidrátját, zsírját és rostját (gramm) becsüld meg. Egész, nem negatív számokra kerekíts. Ezek becslések, nem mért adatok. Ha egy fő hozzávaló bizonytalan, a legvalószínűbbet válaszd és a confidence legyen low.', 'Identifică alimentele vizibile. Estimează porțiile după indicii vizuale (farfurie, tacâmuri, mâini) și explică presupunerile, inclusiv uleiul și sosurile probabile. Estimează TOTALUL mesei: calorii (kcal), proteine, carbohidrați, grăsimi și fibre (grame). Rotunjește la numere întregi nenegative. Sunt estimări, nu măsurători. Dacă un ingredient principal este incert, alege varianta probabilă și setează confidence la low.')}

${t('Return a brief food list and portion assumptions. Then one JSON block with this exact schema and your estimates:', 'Adj egy rövid étellistát és az adagbecslés indoklását. Utána egy JSON-blokk következzen pontosan ezzel a szerkezettel, a saját becsléseddel:', 'Răspunde cu o listă scurtă de alimente și presupunerile despre porții. Apoi un bloc JSON cu exact această structură și estimările tale:')}
${_pretty(sample.toJson())}

${t('Keep type, date and slot exactly as shown. name: short meal name, at most 60 characters. assumptions: at most 500 characters, one line. confidence must be low, medium or high. Numeric fields contain whole numbers only, no units. If there is no food, return only {"type":"nutritrack-meal-v1","food":false}.', 'A type, date és slot értéke maradjon pontosan a mintában megadott. name: rövid ételnév, legfeljebb 60 karakter. assumptions: egy sor, legfeljebb 500 karakter. confidence: low, medium vagy high. A számmezőkbe csak egész szám kerüljön, mértékegység nélkül. Ha nincs étel a képen, csak ezt add vissza: {"type":"nutritrack-meal-v1","food":false}.', 'Păstrează type, date și slot exact ca în exemplu. name: nume scurt, maximum 60 de caractere. assumptions: o singură linie, maximum 500 de caractere. confidence: low, medium sau high. Câmpurile numerice conțin doar numere întregi, fără unități. Dacă nu există mâncare, răspunde doar cu {"type":"nutritrack-meal-v1","food":false}.')}

${t('After JSON, generate a Markdown link and repeat the complete raw URL on the LAST line:', 'A JSON után adj egy Markdown-hivatkozást, majd az UTOLSÓ sorban ismételd meg a teljes, nyers URL-t:', 'După JSON, generează un link Markdown, apoi repetă URL-ul brut complet pe ULTIMA linie:')}
[${t('Review in NutriTrack', 'Ellenőrzés a NutriTrackben', 'Verifică în NutriTrack')}](${sample.link(bridge: bridge)})
${sample.link(bridge: bridge)}

${t('Replace example values with your estimates in BOTH links. The URL must begin exactly with', 'Mindkét hivatkozásban cseréld a példa értékeit a becslésedre. Az URL kezdete pontosan ez legyen:', 'Înlocuiește valorile exemplului cu estimările tale în AMBELE linkuri. URL-ul începe exact cu')} $link
${t('URL-encode text as UTF-8 (spaces %20, diacritics encoded), keep & between fields, not &amp;. Include name, kcal, protein, carbs, fat, fiber, confidence, assumptions, date and slot. The final raw URL is a single line, without backticks, quotes or punctuation after it. Never use another app’s domain. The user will review and edit before saving. Put all explanations BEFORE the final links.', 'A szöveget UTF-8 URL-kódolással add meg (szóköz: %20, ékezetek kódolva). A mezők között & legyen, ne &amp;. Mezők: name, kcal, protein, carbs, fat, fiber, confidence, assumptions, date, slot. Az utolsó nyers URL egyetlen sor legyen, idézőjel, kódjelölés és utána írt írásjel nélkül. Más app domainjét ne használd. A felhasználó mentés előtt ellenőrzi és módosíthatja az adatokat. Minden magyarázat a végső hivatkozások ELŐTT legyen.', 'Codifică textul URL în UTF-8 (spații %20, diacritice codificate). Între câmpuri pune &, nu &amp;. Include name, kcal, protein, carbs, fat, fiber, confidence, assumptions, date și slot. URL-ul brut final trebuie să fie pe o linie, fără backticks, ghilimele sau punctuație după el. Nu folosi domeniul altei aplicații. Utilizatorul verifică și poate edita înainte de salvare. Toate explicațiile apar ÎNAINTEA linkurilor finale.')}
''';
}

String _pretty(Map<String, Object> value) =>
    const JsonEncoder.withIndent('  ').convert(value);
