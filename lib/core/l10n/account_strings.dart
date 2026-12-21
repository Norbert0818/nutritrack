String accountText(String lang, String en, String hu, String ro) => lang == 'hu'
    ? hu
    : lang == 'ro'
    ? ro
    : en;
String accountMessage(String lang, String code) => switch (code) {
  'account_already_active' => accountText(
    lang,
    'Sign out before creating another account.',
    'Új fiók létrehozása előtt jelentkezz ki.',
    'Deconectează-te înainte să creezi un alt cont.',
  ),
  'cloud_account_mismatch' => accountText(
    lang,
    'Cloud data did not match the active account and was not loaded. Check the database ownership policies.',
    'A felhőadatok nem az aktív fiókhoz tartoztak, ezért nem töltöttük be őket. Ellenőrizd az adatbázis jogosultságait.',
    'Datele din cloud nu aparțineau contului activ și nu au fost încărcate. Verifică politicile bazei de date.',
  ),
  'connection_ok' => accountText(
    lang,
    'The account server is reachable and email registration is enabled. This check does not create an account.',
    'A fiókszerver elérhető, az e-mailes regisztráció engedélyezett. Ez az ellenőrzés nem hoz létre fiókot.',
    'Serverul conturilor este accesibil, iar înregistrarea prin e-mail este activă. Verificarea nu creează un cont.',
  ),
  'network_permission' => accountText(
    lang,
    'The operating system blocked the app connection. Check its Android internet permission and network restrictions.',
    'Az operációs rendszer blokkolta az app kapcsolatát. Ellenőrizd az Android internetengedélyét és a hálózati korlátozásokat.',
    'Sistemul de operare a blocat conexiunea aplicației. Verifică permisiunea Android de internet și restricțiile de rețea.',
  ),
  'dns_failed' => accountText(
    lang,
    'The phone cannot resolve the account server address. Try mobile data or another Wi-Fi; check Private DNS or VPN settings.',
    'A telefon nem tudja feloldani a fiókszerver címét. Próbáld mobilnettel vagy másik Wi-Fi-vel; ellenőrizd a Privát DNS és VPN beállítását.',
    'Telefonul nu poate rezolva adresa serverului. Încearcă date mobile sau alt Wi-Fi; verifică DNS privat și VPN.',
  ),
  'tls_failed' => accountText(
    lang,
    'A secure connection to the account server failed. Check automatic date/time and device updates.',
    'Nem sikerült biztonságos kapcsolatot létrehozni a fiókszerverrel. Ellenőrizd az automatikus dátumot/időt és a készülék frissítéseit.',
    'Conexiunea securizată cu serverul a eșuat. Verifică data/ora automată și actualizările dispozitivului.',
  ),
  'client_error' => accountText(
    lang,
    'The app could not complete the account request. The reference below identifies a client error; it does not mean your internet is off.',
    'Az alkalmazás nem tudta befejezni a fiókkérést. Az alábbi hibakód klienshibát jelez; ez nem jelenti azt, hogy nincs interneted.',
    'Aplicația nu a putut finaliza cererea. Referința indică o eroare în aplicație; nu înseamnă că nu ai internet.',
  ),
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
  'unexpected_response' => accountText(
    lang,
    'The server replied, but not with the expected authentication response. Check the URL and any proxy or captive Wi-Fi page.',
    'A szerver válaszolt, de nem a várt hitelesítési választ adta. Ellenőrizd az URL-t és az esetleges proxyt vagy Wi-Fi beléptető oldalt.',
    'Serverul a răspuns, dar nu cu răspunsul de autentificare așteptat. Verifică URL-ul și eventualul proxy sau portal Wi-Fi.',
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
    'The confirmation link request was accepted. Check your inbox and spam folder. Delivery is not confirmed by this response.',
    'A megerősítő link kérését a szerver fogadta. Nézd meg a beérkezett leveleket és a Spam mappát. Ez a válasz a kézbesítést még nem igazolja.',
    'Solicitarea linkului a fost acceptată. Verifică mesajele primite și Spam. Acest răspuns nu confirmă livrarea.',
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
  'confirmation_wait' => accountText(
    lang,
    'Wait for the request timer before requesting another confirmation link. The server may apply a longer email limit.',
    'A következő megerősítő link kérése előtt várd meg a visszaszámlálást. A szerver levélküldési korlátja ennél hosszabb is lehet.',
    'Așteaptă terminarea cronometrului înainte să soliciți alt link. Serverul poate aplica o limită de e-mail mai lungă.',
  ),
  'mail_rate_limit' => accountText(
    lang,
    'No new confirmation email can be sent right now because the sending limit was reached. Try later or use a recent confirmation link already received.',
    'Most nem küldhető új megerősítő levél, mert elértük a levélküldési korlátot. Próbáld később, vagy használd a már megérkezett, még érvényes hivatkozást.',
    'Momentan nu se poate trimite alt e-mail de confirmare: limita de trimitere a fost atinsă. Încearcă mai târziu sau folosește un link recent deja primit.',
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
    'The app could not reach the account server. Your phone may still have internet. Use the connection check below.',
    'Az app nem érte el a fiókszervert. A telefonon ettől még lehet internet. Futtasd az alábbi kapcsolatellenőrzést.',
    'Aplicația nu a putut accesa serverul conturilor. Telefonul poate avea internet. Folosește verificarea conexiunii de mai jos.',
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
