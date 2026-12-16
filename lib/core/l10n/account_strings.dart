String accountText(String lang, String en, String hu, String ro) => lang == 'hu'
    ? hu
    : lang == 'ro'
    ? ro
    : en;
String accountMessage(String lang, String code) => switch (code) {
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
    'Check your email and confirm the account, then sign in here. No session exists until confirmation. Check spam too.',
    'Nézd meg az e-mailjeidet, erősítsd meg a fiókot, majd itt jelentkezz be. A megerősítésig még nem vagy belépve. A spam mappát is ellenőrizd.',
    'Verifică e-mailul, confirmă contul, apoi autentifică-te aici. Până la confirmare nu ești autentificat. Verifică și spamul.',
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
  _ => accountText(
    lang,
    'The account action failed. Try again.',
    'A fiókművelet nem sikerült. Próbáld újra.',
    'Operațiunea contului a eșuat. Încearcă din nou.',
  ),
};
