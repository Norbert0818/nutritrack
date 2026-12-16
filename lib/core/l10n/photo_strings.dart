import 'account_strings.dart';

String photoMessage(String lang, String code) => switch (code) {
  'login_required' || 'session_changed' => accountText(
    lang,
    'Sign in to use Photo AI.',
    'A Fotó AI használatához jelentkezz be.',
    'Autentifică-te pentru Foto AI.',
  ),
  'rate_limit' => accountText(
    lang,
    'The daily photo limit has been reached. Try again later.',
    'Elérted a napi fotóelemzési keretet. Próbáld később.',
    'Ai atins limita zilnică de analize foto. Încearcă mai târziu.',
  ),
  'not_configured' => accountText(
    lang,
    'Photo analysis is not available yet. Try again later.',
    'A fotóelemzés még nem elérhető. Próbáld később.',
    'Analiza foto nu este încă disponibilă. Încearcă mai târziu.',
  ),
  'no_food' => accountText(
    lang,
    'No meal could be identified. Try another photo.',
    'Nem sikerült ételt azonosítani. Próbálj másik fotót.',
    'Nu s-a identificat o masă. Încearcă altă fotografie.',
  ),
  'invalid_image' => accountText(
    lang,
    'The photo could not be processed. Choose a smaller image.',
    'A fotót nem sikerült feldolgozni. Válassz kisebb képet.',
    'Fotografia nu a putut fi procesată. Alege o imagine mai mică.',
  ),
  'invalid_result' => accountText(
    lang,
    'The estimate was incomplete. Try again.',
    'A becslés hiányos volt. Próbáld újra.',
    'Estimarea a fost incompletă. Încearcă din nou.',
  ),
  _ => accountText(
    lang,
    'Analysis failed. Check your connection and try again.',
    'Az elemzés nem sikerült. Ellenőrizd a kapcsolatot, és próbáld újra.',
    'Analiza a eșuat. Verifică conexiunea și încearcă din nou.',
  ),
};
