import '../../data/models/models.dart';

abstract final class FoodStrings {
  static const _text = <String, List<String>>{
    'kitchen': ['My kitchen', 'Konyhám', 'Bucătăria mea'],
    'products': ['Products', 'Termékek', 'Produse'],
    'recipes': ['Recipes', 'Receptek', 'Rețete'],
    'my_recipes': ['My recipes', 'Saját receptek', 'Rețetele mele'],
    'new': ['New', 'Új', 'Nou'],
    'new_product': ['New product', 'Új saját termék', 'Produs propriu nou'],
    'edit_product': [
      'Edit product',
      'Termék szerkesztése',
      'Editează produsul',
    ],
    'new_recipe': ['New recipe', 'Új saját recept', 'Rețetă proprie nouă'],
    'search_products': [
      'Search my products',
      'Keresés a termékeimben',
      'Caută în produsele mele',
    ],
    'search_food': ['Search by name', 'Keresés név alapján', 'Caută după nume'],
    'no_products': [
      'Your shelf is ready',
      'Itt a saját polcod',
      'Raftul tău este pregătit',
    ],
    'no_products_note': [
      'Save a product label once, then add any amount to your diary.',
      'Mentsd el egyszer a címke adatait, majd bármilyen mennyiséget hozzáadhatsz a naplóhoz.',
      'Salvează o dată valorile de pe etichetă, apoi adaugă orice cantitate în jurnal.',
    ],
    'no_results': ['No matching items', 'Nincs találat', 'Niciun rezultat'],
    'name': ['Product name', 'Termék neve', 'Numele produsului'],
    'brand': [
      'Brand / store (optional)',
      'Márka / üzlet (opcionális)',
      'Marcă / magazin (opțional)',
    ],
    'barcode': [
      'Barcode (optional)',
      'Vonalkód (opcionális)',
      'Cod de bare (opțional)',
    ],
    'label': [
      'Label values per 100 g',
      'Címkeértékek 100 g-ra',
      'Valorile etichetei la 100 g',
    ],
    'label_note': [
      'Enter the values on the package. Amount eaten is chosen when you log it.',
      'A csomagoláson szereplő értékeket add meg. Az elfogyasztott mennyiséget naplózáskor választod ki.',
      'Introdu valorile de pe ambalaj. Cantitatea consumată se alege la adăugarea în jurnal.',
    ],
    'save_product': ['Save product', 'Termék mentése', 'Salvează produsul'],
    'saved': ['Saved', 'Mentve', 'Salvat'],
    'save_failed': [
      'Could not save. Check the values and try again.',
      'Nem sikerült menteni. Ellenőrizd az adatokat, és próbáld újra.',
      'Salvarea nu a reușit. Verifică valorile și încearcă din nou.',
    ],
    'invalid': [
      'Enter a valid, nonnegative number.',
      'Érvényes, nem negatív számot adj meg.',
      'Introdu un număr valid, nenegativ.',
    ],
    'required': ['Enter a name.', 'Adj meg nevet.', 'Introdu un nume.'],
    'protein': ['Protein (g)', 'Fehérje (g)', 'Proteine (g)'],
    'carbs': ['Carbs (g)', 'Szénhidrát (g)', 'Carbohidrați (g)'],
    'fat': ['Fat (g)', 'Zsír (g)', 'Grăsimi (g)'],
    'add_food': ['Log food', 'Étel naplózása', 'Adaugă aliment'],
    'add': ['Add to diary', 'Hozzáadás a naplóhoz', 'Adaugă în jurnal'],
    'meal': ['Meal', 'Étkezés', 'Masă'],
    'amount': [
      'Amount eaten (g)',
      'Elfogyasztott mennyiség (g)',
      'Cantitate consumată (g)',
    ],
    'amount_invalid': [
      'Enter more than 0 and at most 100,000 g.',
      '0-nál több, legfeljebb 100 000 grammot adj meg.',
      'Introdu mai mult de 0 și cel mult 100.000 g.',
    ],
    'this_amount': [
      'For this amount',
      'Erre a mennyiségre',
      'Pentru această cantitate',
    ],
    'cancel': ['Cancel', 'Mégse', 'Anulează'],
    'edit': ['Edit', 'Szerkesztés', 'Editează'],
    'delete': ['Delete', 'Törlés', 'Șterge'],
    'delete_title': [
      'Delete saved product?',
      'Törlöd a mentett terméket?',
      'Ștergi produsul salvat?',
    ],
    'delete_note': [
      'Past diary entries keep their recorded values.',
      'A korábbi naplóbejegyzések megőrzik a rögzített értékeiket.',
      'Înregistrările anterioare păstrează valorile salvate.',
    ],
    'quick': ['Quick entry', 'Gyors bevitel', 'Adăugare rapidă'],
    'quick_note': [
      'Enter totals for what you ate. This adds an extra entry without changing your planned meals.',
      'Az elfogyasztott étel összértékeit add meg. Új tételként kerül a naplóba, a tervezett étkezések mellé.',
      'Introdu totalurile pentru ce ai consumat. Se adaugă o înregistrare nouă, alături de mesele planificate.',
    ],
    'food_name': [
      'Food / snack name',
      'Étel / nasi neve',
      'Numele alimentului / gustării',
    ],
    'scan': ['Scan barcode', 'Vonalkód beolvasása', 'Scanează codul de bare'],
    'scanning': [
      'Point the camera at the barcode',
      'Irányítsd a kamerát a vonalkódra',
      'Îndreaptă camera spre codul de bare',
    ],
    'lookup': [
      'Looking up the label…',
      'Címkeadatok keresése…',
      'Se caută valorile etichetei…',
    ],
    'scan_missing': [
      'Label not found. You can enter it manually.',
      'Nincs címkeadat. Kézzel megadhatod.',
      'Eticheta nu a fost găsită. O poți introduce manual.',
    ],
    'add_snack': ['Add a snack', 'Uzsonna hozzáadása', 'Adaugă o gustare'],
    'empty_meal': [
      'Nothing here yet. Add something you ate.',
      'Még nincs bejegyzés. Add hozzá, amit ettél.',
      'Nicio înregistrare încă. Adaugă ce ai consumat.',
    ],
    'eaten': ['Eaten', 'Elfogyasztva', 'Consumat'],
    'planned': ['Planned', 'Tervezett', 'Planificat'],
    'remaining': ['Remaining', 'Még maradt', 'Mai rămân'],
    'over': ['Above target', 'A keret felett', 'Peste obiectiv'],
    'day_balance': ['Your daily balance', 'Napi egyensúlyod', 'Bilanțul zilei'],
    'plan': [
      'Plan your meals',
      'Tervezd meg az étkezéseidet',
      'Planifică mesele',
    ],
    'details': [
      'Target calculation',
      'A napi keret számítása',
      'Calculul obiectivului',
    ],
    'recipe_missing': [
      'Add your own recipe or check the recipe database.',
      'Adj hozzá saját receptet, vagy ellenőrizd a receptadatbázist.',
      'Adaugă o rețetă proprie sau verifică baza de rețete.',
    ],
    'diary': ['Diary', 'Napló', 'Jurnal'],
    'portion': ['Servings eaten', 'Elfogyasztott adag', 'Porții consumate'],
    'grams': ['Grams', 'Gramm', 'Grame'],
    'servings': ['Servings', 'Adag', 'Porții'],
    'no_recipe': [
      'No recipes here yet',
      'Még nincs itt recept',
      'Încă nu există rețete',
    ],
    'choose_amount': [
      'Choose amount',
      'Mennyiség választása',
      'Alege cantitatea',
    ],
  };
  static String t(String lang, String key) =>
      _text[key]?[lang == 'hu'
          ? 1
          : lang == 'ro'
          ? 2
          : 0] ??
          key;
  static String number(num value) =>
      value.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
  static String nutrients(NutritionValues value) =>
      '${number(value.kcal)} kcal  ·  P ${number(value.protein)}  C ${number(value.carbs)}  F ${number(value.fat)} g';
}
