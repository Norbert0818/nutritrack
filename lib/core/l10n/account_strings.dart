String accountText(String lang, String en, String hu, String ro) => lang == 'hu'
    ? hu
    : lang == 'ro'
    ? ro
    : en;
String accountMessage(String lang, String code) => switch (code) {
  'connection_timeout' => accountText(
    lang,
    'The server did not respond in time. Try again shortly.',
    'A szerver nem válaszolt időben. Próbáld újra rövidesen.',
    'Serverul nu a răspuns la timp. Încearcă din nou în curând.',
  ),
  'mail_delivery_restricted' => accountText(
    lang,
    'The server is not allowed to send email to this address. The project owner must check SMTP settings.',
    'A szerver nem küldhet megerősítő levelet erre a címre. A projekt tulajdonosának ellenőriznie kell az SMTP-beállításokat.',
    'Serverul nu poate trimite e-mail la această adresă. Proprietarul proiectului trebuie să verifice setările SMTP.',
  ),
  'invalid_email' => accountText(
    lang,
    'This email address was rejected. Check it and try again.',
    'A szerver elutasította ezt az e-mail-címet. Ellenőrizd a címet.',
    'Adresa de e-mail a fost respinsă. Verifică adresa.',
  ),
  'invalid_details' => accountText(
    lang,
    'The server rejected the submitted details. Check the email and password requirements.',
    'A szerver elutasította a megadott adatokat. Ellenőrizd az e-mail-címet és a jelszókövetelményeket.',
    'Serverul a respins datele. Verifică adresa și cerințele parolei.',
  ),
  'captcha_required' => accountText(
    lang,
    'The server requires a CAPTCHA that this sign-in screen cannot complete. The project owner must check CAPTCHA configuration.',
    'A szerver CAPTCHA-ellenőrzést kér, amely ezen a képernyőn nincs beállítva. A projekt tulajdonosának ellenőriznie kell a CAPTCHA-konfigurációt.',
    'Serverul cere CAPTCHA, care nu este configurat pe acest ecran. Proprietarul trebuie să verifice setările CAPTCHA.',
  ),
  'configuration_error' => accountText(
    lang,
    'The authentication configuration was rejected. Check the project URL and public app key.',
    'A szerver elutasította a hitelesítési konfigurációt. Ellenőrizni kell a projekt URL-jét és a nyilvános alkalmazáskulcsot.',
    'Configurația de autentificare a fost respinsă. Verifică URL-ul proiectului și cheia publică.',
  ),
  'server_error' => accountText(
    lang,
    'The account server returned an error. The project owner needs to check the authentication logs.',
    'A fiókszerver hibát jelzett. A projekt tulajdonosának meg kell néznie a hitelesítési naplót.',
    'Serverul conturilor a returnat o eroare. Proprietarul trebuie să verifice jurnalele de autentificare.',
  ),
  'confirmation_invalid' => accountText(
    lang,
    'The code is incorrect or expired. Request a new email.',
    'A kód hibás vagy lejárt. Kérj új megerősítő e-mailt.',
    'Codul este incorect sau a expirat. Solicită un e-mail nou.',
  ),
  'signed_in' => accountText(
    lang,
    'You are signed in.',
    'Sikeresen bejelentkeztél.',
    'Te-ai autentificat.',
  ),
  'confirmation_sent' => accountText(
    lang,
    'Confirmation email requested. Check your inbox and spam folder.',
    'Megerősítő e-mailt kértünk. Nézd meg a beérkezett leveleket és a spam mappát.',
    'Am solicitat e-mailul de confirmare. Verifică mesajele primite și folderul spam.',
  ),
  'invalid_credentials' => accountText(
    lang,
    'Incorrect email or password.',
    'Hibás e-mail-cím vagy jelszó.',
    'E-mail sau parolă incorectă.',
  ),
  'email_not_confirmed' => accountText(
    lang,
    'Confirm your email first.',
    'Előbb erősítsd meg az e-mail-címedet.',
    'Confirmă mai întâi adresa de e-mail.',
  ),
  'weak_password' => accountText(
    lang,
    'Choose a stronger password with at least 8 characters.',
    'Adj meg erősebb, legalább 8 karakteres jelszót.',
    'Alege o parolă mai puternică, de cel puțin 8 caractere.',
  ),
  'email_exists' => accountText(
    lang,
    'An account may already exist. Try signing in.',
    'Ehhez a címhez már tartozhat fiók. Próbálj bejelentkezni.',
    'Poate există deja un cont. Încearcă autentificarea.',
  ),
  'rate_limit' => accountText(
    lang,
    'Too many attempts. Please wait before trying again.',
    'Túl sok próbálkozás. Várj egy kicsit, majd próbáld újra.',
    'Prea multe încercări. Așteaptă înainte să încerci din nou.',
  ),
  'signup_disabled' => accountText(
    lang,
    'Email registration is disabled on the server.',
    'A szerveren nincs engedélyezve az e-mailes regisztráció.',
    'Înregistrarea prin e-mail nu este activată pe server.',
  ),
  'session_expired' => accountText(
    lang,
    'Your session expired. Sign in again.',
    'Lejárt a bejelentkezésed. Jelentkezz be újra.',
    'Sesiunea a expirat. Autentifică-te din nou.',
  ),
  'connection_failed' => accountText(
    lang,
    'Cannot connect. Check your internet connection and try again.',
    'Nem sikerült kapcsolódni. Ellenőrizd az internetet, majd próbáld újra.',
    'Conectarea a eșuat. Verifică internetul și încearcă din nou.',
  ),
  'cloud_failed' => accountText(
    lang,
    'You are signed in, but cloud data could not be loaded. Local data remains available.',
    'Be vagy jelentkezve, de a felhőadatokat nem sikerült betölteni. A helyi adatok elérhetők.',
    'Ești autentificat, dar datele din cloud nu au putut fi încărcate. Datele locale rămân disponibile.',
  ),
  'cloud_loaded' => accountText(
    lang,
    'Cloud data loaded.',
    'Felhőadatok betöltve.',
    'Datele din cloud au fost încărcate.',
  ),
  _ => accountText(
    lang,
    'The account action failed. Try again.',
    'A fiókművelet nem sikerült. Próbáld újra.',
    'Operațiunea contului a eșuat. Încearcă din nou.',
  ),
};
