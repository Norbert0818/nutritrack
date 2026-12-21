import 'account_strings.dart';

String photoMessage(String lang, String code) => switch (code) {
  'connection_failed' ||
  'connection_timeout' ||
  'dns_failed' ||
  'tls_failed' ||
  'network_permission' => accountMessage(lang, code),
  'connection_ok' => accountText(
    lang,
    'The AI server is reachable and the allowance could be loaded. This check does not analyze a photo.',
    'Az AI-szerver elérhető, a keret betöltődött. Ez az ellenőrzés nem elemez fotót.',
    'Serverul AI este accesibil și limita a fost încărcată. Verificarea nu analizează fotografii.',
  ),
  'provider_key_rejected' => accountText(
    lang,
    'The AI provider rejected access. Its server configuration needs attention.',
    'Az AI-szolgáltató elutasította a hozzáférést. A szerver beállítását ellenőrizni kell.',
    'Furnizorul AI a refuzat accesul. Configurarea serverului trebuie verificată.',
  ),
  'provider_model_unavailable' => accountText(
    lang,
    'The configured AI model is not available.',
    'A beállított AI-modell nem érhető el.',
    'Modelul AI configurat nu este disponibil.',
  ),
  'provider_request_rejected' || 'invalid_request' => accountText(
    lang,
    'The analysis request was rejected by the server.',
    'Az elemzési kérést a szerver elutasította.',
    'Cererea de analiză a fost respinsă de server.',
  ),
  'provider_unavailable' || 'auth_unavailable' => accountText(
    lang,
    'A server needed for analysis is temporarily unavailable.',
    'Az elemzéshez szükséges szerver jelenleg nem érhető el.',
    'Un server necesar analizei este momentan indisponibil.',
  ),
  'provider_timeout' => accountText(
    lang,
    'The AI server did not finish in time. Try again later.',
    'Az AI-szerver nem végzett időben. Próbáld később.',
    'Serverul AI nu a terminat la timp. Încearcă mai târziu.',
  ),
  'function_boot_failed' => accountText(
    lang,
    'The AI server could not start. Its deployment needs checking.',
    'Az AI-szerver nem tudott elindulni. A telepítését ellenőrizni kell.',
    'Serverul AI nu a putut porni. Trebuie verificată implementarea.',
  ),
  'deployment_outdated' => accountText(
    lang,
    'The AI server needs updating before this check can run.',
    'Az ellenőrzéshez frissíteni kell az AI-szervert.',
    'Serverul AI trebuie actualizat pentru această verificare.',
  ),
  'image_processing_failed' => accountText(
    lang,
    'The image could not be prepared for upload. Choose another photo.',
    'A képet nem sikerült előkészíteni a feltöltéshez. Válassz másik fotót.',
    'Imaginea nu a putut fi pregătită pentru încărcare. Alege altă fotografie.',
  ),
  'server_error' || 'analysis_failed' => accountText(
    lang,
    'The AI server could not complete the analysis. See the reference below.',
    'Az AI-szerver nem tudta befejezni az elemzést. A hibakód alul látható.',
    'Serverul AI nu a putut finaliza analiza. Vezi referința de mai jos.',
  ),
  'usage_unavailable' => accountText(
    lang,
    'Your allowance could not be loaded. Refresh before starting analysis.',
    'A keretedet nem sikerült betölteni. Elemzés előtt frissítsd.',
    'Nu s-a putut încărca limita. Actualizează înainte de analiză.',
  ),
  'daily_limit' => accountText(
    lang,
    'Your daily allowance is used up. It renews at the time below.',
    'A napi kereted elfogyott. Az alábbi időpontban újul meg.',
    'Ai consumat limita zilnică. Se reînnoiește la ora de mai jos.',
  ),
  'monthly_limit' => accountText(
    lang,
    'Your monthly allowance is used up. It renews at the time below.',
    'A havi kereted elfogyott. Az alábbi időpontban újul meg.',
    'Ai consumat limita lunară. Se reînnoiește la data de mai jos.',
  ),
  'shared_daily_limit' || 'shared_monthly_limit' => accountText(
    lang,
    'The shared AI allowance is used up. Analysis resumes when it renews; your personal credits remain.',
    'Az app közös AI-kerete elfogyott. Megújuláskor újra lehet elemezni; a személyes kereted megmarad.',
    'Limita comună AI a fost consumată. Analiza revine la reînnoire; creditele tale personale rămân.',
  ),
  'shared_rate_limit' => accountText(
    lang,
    'AI is busy. Please wait a few seconds.',
    'Az AI most foglalt. Várj néhány másodpercet.',
    'AI este ocupat. Așteaptă câteva secunde.',
  ),
  'provider_limit' => accountText(
    lang,
    'The AI provider reached its allowance. Analysis is paused; no paid fallback is used.',
    'Az AI-szolgáltató kerete betelt. Az elemzés szünetel, fizetős tartalékmodellt nem használunk.',
    'Cota furnizorului AI a fost atinsă. Analiza este suspendată; nu folosim un model alternativ plătit.',
  ),
  'budget_disabled' => accountText(
    lang,
    'Photo analysis is currently paused.',
    'A fotóelemzés jelenleg szünetel.',
    'Analiza foto este suspendată momentan.',
  ),
  'login_required' || 'session_changed' => accountText(
    lang,
    'Sign in to use Photo AI.',
    'A Fotó AI használatához jelentkezz be.',
    'Autentifică-te pentru Foto AI.',
  ),
  'rate_limit' => accountText(
    lang,
    'AI requests are currently limited. Try again later.',
    'Az AI most kérési korlátot jelzett. Próbáld később.',
    'Cererile AI sunt limitate momentan. Încearcă mai târziu.',
  ),
  'not_configured' => accountText(
    lang,
    'The Photo AI server setup is incomplete.',
    'A Fotó AI szerverbeállítása hiányos.',
    'Configurarea serverului Foto AI este incompletă.',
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
    'The analysis could not be completed. Try again later.',
    'Az elemzést nem sikerült befejezni. Próbáld később.',
    'Analiza nu a putut fi finalizată. Încearcă mai târziu.',
  ),
};
