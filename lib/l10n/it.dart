/// Italian texts. The key is the English text written in the app: see tr() in
/// l10n.dart. {0}, {1}… are values put in by the app. A text used in several
/// screens is listed once, under the first file that uses it.
const italian = <String, String>{
  // ---- lib/data/activity_models.dart
  'Competition': 'Gara',
  'Training': 'Allenamento',
  'Camp': 'Raduno',
  'Event': 'Evento',
  'Other': 'Altro',
  'Draft (only admins see it)': 'Bozza (visibile solo agli admin)',
  'Open for registration': 'Iscrizioni aperte',
  'Registration closed': 'Iscrizioni chiuse',
  'Completed': 'Conclusa',
  'Archived': 'Archiviata',
  'Other race': 'Altra gara',
  'Sprint': 'Sprint',
  'Middle': 'Middle',
  'Long': 'Long',
  'Relay': 'Staffetta',
  'Sprint relay': 'Sprint relay',
  'Level': 'Livello',
  'Course': 'Percorso',
  'Colours of the national races': 'Colori delle gare nazionali',
  'Taking part': 'Partecipa',
  'Not taking part': 'Non partecipa',
  'Not taking part (cancelled late)': 'Non partecipa (annullata in ritardo)',
  'Yes / no': 'Sì / no',
  'Single choice': 'Scelta singola',
  'Multiple choice': 'Scelta multipla',
  'Free text': 'Testo libero',
  'Number': 'Numero',
  'Registered': 'Iscrizione attiva',
  'Cancelled': 'Annullata',
  'Cancelled late': 'Annullata in ritardo',
  'Took part': 'Ha partecipato',
  'Did not show up': 'Assente',
  'Just coming along': 'Solo accompagnatore',
  'Yes': 'Sì',
  'No': 'No',

  // ---- lib/data/budget_models.dart
  'Entry fee {0}': 'Quota gara {0}',
  'Travel {0}': 'Viaggio {0}',
  'Accommodation {0}': 'Alloggio {0}',
  'Other {0}': 'Altro {0}',
  'Waiver − {0}': 'Contributo del club − {0}',
  'Your car − {0}': 'La tua auto − {0}',
  'Accommodation you paid − {0}': 'Alloggio pagato da te − {0}',
  '{0} you paid − {1}': '{0}: pagato da te − {1}',
  'Other − {0}': 'Altro − {0}',

  // ---- lib/data/fiso_calendar.dart
  'Organiser: {0}\nImported from the FISO calendar. Start time to be confirmed.':
      'Organizzatore: {0}\nImportata dal calendario FISO. Orario di partenza da confermare.',
  'This is not a FISO calendar file.': 'Questo non è un file del calendario FISO.',
  'Line {0} of the file cannot be read.': 'La riga {0} del file non è leggibile.',

  // ---- lib/data/models.dart
  'Club athlete, competitive': 'Atleta del club, agonista',
  'Club athlete, non-competitive': 'Atleta del club, non agonista',
  'To pay': 'Da pagare',
  'Late cancellation': 'Annullamento in ritardo',
  'Waiver': 'Contributo del club',
  'Discount': 'Sconto',
  'Payment': 'Pagamento',
  'Refund': 'Rimborso',
  'Credit': 'Credito',
  'Travel expense': 'Spesa di viaggio',
  'Adjustment': 'Rettifica',

  // ---- lib/data/reports.dart
  'Surname': 'Cognome',
  'Name#first name': 'Nome',
  'Year': 'Anno',
  'Sex': 'Sesso',
  'FISO card': 'Tessera FISO',
  'SI card': 'SI card',
  'Travels with the club': 'Viaggia con il club',
  'Leaves from': 'Parte da',
  'Places in their car': 'Posti nella propria auto',
  'Accommodation with the club': 'Alloggio con il club',
  'yes': 'sì',
  'no': 'no',
  '{0} taking part': 'Partecipano: {0}',
  '{0} registered': 'Iscritti: {0}',
  '{0} just coming along': 'Solo accompagnatori: {0}',
  'Category': 'Categoria',
  'Note': 'Nota',
  'Direttivo note': 'Nota per il Direttivo',
  '{0} people': 'Persone: {0}',
  '{0} – balances': '{0} – saldi',
  '{0} · amounts in € · > 0 owes the club, < 0 credit · total {1}':
      '{0} · importi in € · > 0 deve al club, < 0 credito · totale {1}',
  'Family': 'Famiglia',
  'Balance': 'Saldo',
  'Waiting for approval': 'In attesa di approvazione',
  'approved': 'approvato',
  'waiting': 'in attesa',
  'rejected': 'rifiutato',
  '{0} – balance entries': '{0} – movimenti',
  '{0} · amounts in € · > 0 owed to the club, < 0 paid or credit':
      '{0} · importi in € · > 0 dovuto al club, < 0 pagato o credito',
  'Date': 'Data',
  'Person': 'Persona',
  'Kind': 'Tipo',
  'Activity / trip': 'Attività / trasferta',
  'Description': 'Descrizione',
  'Amount': 'Importo',
  'Status': 'Stato',

  // ---- lib/data/repository.dart
  'The member view needs the database update 0017_member_view.sql.':
      "La vista come socio richiede l'aggiornamento del database 0017_member_view.sql.",

  // ---- lib/data/travel_models.dart
  'Cuneo/Borgo': 'Cuneo/Borgo',
  'Torino': 'Torino',
  'Puts their car': 'Mette la propria auto',
  'Puts their car ({0})': 'Mette la propria auto ({0})',
  'Own travel': 'Viaggio per conto proprio',
  'Leaves from: {0}': 'Parte da: {0}',
  'Club accommodation': 'Alloggio del club',
  'Own accommodation': 'Alloggio per conto proprio',
  '1 place': '1 posto',
  '{0} places': '{0} posti',
  '{0} travel with the club': 'In viaggio con il club: {0}',
  '1 car': '1 auto',
  '{0} cars': '{0} auto',
  '{0} in club accommodation': "Nell'alloggio del club: {0}",

  // ---- lib/screens/activities_screen.dart
  'Activity': 'Attività',
  'A competition, training, camp, event…': 'Una gara, un allenamento, un raduno, un evento…',
  'Trip': 'Trasferta',
  'Several races on one journey, e.g. Coppa Italia 1+2':
      'Più gare in un solo viaggio, ad es. Coppa Italia 1+2',
  'New activity': 'Nuova attività',
  'Import FISO calendar': 'Importa calendario FISO',
  'No upcoming activities.': 'Nessuna attività in programma.',
  'Recent': 'Recenti',
  'Registration closes {0}': 'Iscrizioni fino al {0}',
  '{0} / {1} registered': 'Iscritti: {0} / {1}',
  'Draft': 'Bozza',
  'Closed': 'Iscrizioni chiuse',
  'Not open': 'Iscrizioni non aperte',
  'No races yet': 'Ancora nessuna gara',

  // ---- lib/screens/activity_detail_screen.dart
  'Cancel {0}?': "Annullare l'iscrizione di {0}?",
  'Free cancellation is still possible.': 'Puoi ancora annullare gratuitamente.',
  'The free cancellation deadline has passed. The costs the club has already paid will be charged.':
      'Il termine per annullare gratuitamente è passato. Verranno addebitati i costi già pagati dal club.',
  'Keep': 'Mantieni',
  'Cancel registration': 'Annulla iscrizione',
  'Budget': 'Rendiconto',
  'Registrations': 'Iscrizioni',
  'Edit activity': 'Modifica attività',
  'Registration': 'Iscrizione',
  'This race is part of a trip: register for the trip, and choose there the races you run.':
      'Questa gara fa parte di una trasferta: iscriviti alla trasferta e scegli lì le gare che corri.',
  'Go to the trip': 'Vai alla trasferta',
  'Add yourself or your children in the Family tab first.':
      'Prima aggiungi te stesso o i tuoi figli nella scheda Famiglia.',
  'Register someone else': "Iscrivi un'altra persona",
  "Who's coming ({0})": 'Chi viene ({0})',
  'Nobody yet.': 'Ancora nessuno.',
  'Free cancellation until {0}': 'Annullamento gratuito fino al {0}',
  '{0} / {1} places taken': 'Posti occupati: {0} / {1}',
  'Registration not open': 'Iscrizioni non aperte',
  'No answer yet': 'Ancora nessuna risposta',
  'Not registered': 'Nessuna iscrizione',
  'Edit': 'Modifica',
  'Cancel#registration': 'Annulla',
  'Register': 'Iscrivi',
  'Answer': 'Rispondi',
  'Change': 'Cambia',
  'Direttivo: {0}': 'Direttivo: {0}',

  // ---- lib/screens/activity_editor_screen.dart
  'Every question needs a text.': 'Ogni domanda deve avere un testo.',
  '"{0}" needs at least two options.': '"{0}" deve avere almeno due opzioni.',
  'Delete {0}?': 'Eliminare {0}?',
  'The activity is deleted with all its registrations and answers. This cannot be undone.':
      "L'attività viene eliminata con tutte le iscrizioni e le risposte. L'operazione non si può annullare.",
  'Race categories': 'Categorie di gara',
  'Kind of race': 'Tipo di gara',
  'Not set': 'Non impostato',
  'Format': 'Formato',
  'Choosing kind and format fills in the FISO categories':
      'Scegliendo tipo e formato si inseriscono le categorie FISO',
  'FISO level': 'Livello FISO',
  'Decides the default entry fee in the budget':
      'Decide la quota gara predefinita nel rendiconto',
  'No category list: members type any category':
      'Nessun elenco: i soci scrivono una categoria qualsiasi',
  '{0} categories': 'Categorie: {0}',
  'Categories': 'Categorie',
  'Members choose among': 'I soci scelgono tra',
  'No list: members type any category':
      'Nessun elenco: i soci scrivono una categoria qualsiasi',
  'Remove question?': 'Togliere la domanda?',
  'Answers already given to this question will be deleted when you save.':
      'Le risposte già date a questa domanda verranno eliminate al salvataggio.',
  'Remove': 'Togli',
  'Clear': 'Cancella',
  'Delete activity': 'Elimina attività',
  'Save': 'Salva',
  'Details': 'Dettagli',
  'Title *': 'Titolo *',
  'Required': 'Obbligatorio',
  "This race is part of a trip: status, registration dates and the registration form are the trip's.":
      'Questa gara fa parte di una trasferta: stato, date di iscrizione e modulo di iscrizione sono quelli della trasferta.',
  'Type': 'Tipo',
  'Location': 'Luogo',
  'Dates': 'Date',
  'Start': 'Inizio',
  'End': 'Fine',
  'Registration opens': 'Apertura iscrizioni',
  'Registration closes': 'Chiusura iscrizioni',
  'Remind before registration closes': 'Promemoria prima della chiusura delle iscrizioni',
  'The day before, to families that have not answered':
      'Il giorno prima, alle famiglie che non hanno risposto',
  'Free cancellation until': 'Annullamento gratuito fino al',
  'Registration is open as soon as the training is published, and can be cancelled for free until it closes. For a more elaborate training, create a camp.':
      "Le iscrizioni sono aperte appena l'allenamento è pubblicato e si possono annullare gratuitamente fino alla chiusura. Per un allenamento più articolato, crea un raduno.",
  'Maximum participants': 'Numero massimo di partecipanti',
  'Empty = no limit': 'Vuoto = nessun limite',
  "People just coming along don't count": 'I soli accompagnatori non contano',
  'Whole number above 0': 'Numero intero maggiore di 0',
  'Registration form': 'Modulo di iscrizione',
  'Add question': 'Aggiungi domanda',
  'Taking part (yes or no) and notes are always asked.':
      'La partecipazione (sì o no) e le note vengono sempre chieste.',
  'Category, SI card and notes are always asked.':
      'Categoria, SI card e note vengono sempre chieste.',
  'Question': 'Domanda',
  'Options': 'Opzioni',
  'Separated by commas: A, B, C': 'Separate da virgole: A, B, C',
  'Count in summary': 'Conta nel riepilogo',
  'Show ': 'Mostra ',
  'always': 'sempre',
  'only if "{0}" is': 'solo se "{0}" è',
  'Default: ': 'Predefinito: ',
  'none': 'nessuno',
  'Default (optional)': 'Predefinito (facoltativo)',
  'Options ticked by default, separated by commas':
      'Opzioni già selezionate, separate da virgole',

  // ---- lib/screens/admin_registrations_screen.dart
  'Total': 'Totale',
  'Registrations · {0}': 'Iscrizioni · {0}',
  'Export the registrations': 'Esporta le iscrizioni',
  'No category': 'Senza categoria',
  'Summary': 'Riepilogo',
  '{0} not taking part': 'Non partecipano: {0}',
  '{0} cancelled late': 'Annullate in ritardo: {0}',
  '{0} cancelled in time': 'Annullate in tempo: {0}',
  'No answers': 'Nessuna risposta',
  'People': 'Persone',
  'Athletes': 'Atleti',
  'Show not taking part ({0})': 'Mostra chi non partecipa ({0})',
  'Show cancelled ({0})': 'Mostra annullate ({0})',
  'Note: {0}': 'Nota: {0}',
  'Direttivo note: {0}': 'Nota per il Direttivo: {0}',
  '{0} on {1}': '{0} il {1}',

  // ---- lib/screens/athlete_form_screen.dart
  'The profile and all their registrations are deleted. A connected login loses access. This cannot be undone.':
      "Il profilo e tutte le sue iscrizioni vengono eliminati. Un eventuale account collegato perde l'accesso. L'operazione non si può annullare.",
  'Add parent': 'Aggiungi genitore',
  'Add child': 'Aggiungi figlio',
  'Delete person': 'Elimina persona',
  'Parent / adult': 'Genitore / adulto',
  'Child': 'Figlio',
  'Takes part in activities': 'Partecipa alle attività',
  'Right for club waiver at competitions': 'Diritto al contributo del club per le gare',
  'Only admins see this. Yes for juniors (M/W20 or younger) unless you change it':
      'Visibile solo agli admin. Sì per i giovani (M/W20 o meno), se non lo cambi',
  'Membership': 'Tesseramento',
  'First name': 'Nome',
  'Decides the race categories': 'Determina le categorie di gara',
  'Birth year': 'Anno di nascita',
  'Check the year': "Controlla l'anno",
  'Federation number (FISO)': 'Numero tessera FISO',
  'Address': 'Indirizzo',
  'Phone': 'Telefono',
  'Email': 'Email',
  'For the club to write to; not the login email':
      "Per le comunicazioni del club; non è l'email di accesso",
  'Check the email': "Controlla l'email",
  'SI card number': 'Numero SI card',
  'Usual category': 'Categoria abituale',
  'Only used for activities without a category list':
      'Usata solo per le attività senza elenco di categorie',
  'Medical certificate expiry': 'Scadenza certificato medico',
  '{0} (expired)': '{0} (scaduto)',

  // ---- lib/screens/budget_screen.dart
  'Some values are not valid: check the fields in red.':
      'Alcuni valori non sono validi: controlla i campi in rosso.',
  'Budget saved.': 'Rendiconto salvato.',
  'Close the budget?': 'Chiudere il rendiconto?',
  'Each total is written into the club balance: the families see what they owe or what the club owes them, and can pay. The budget can no longer be changed unless you reopen it.':
      'Ogni totale viene scritto nel saldo del club: le famiglie vedono quanto devono o quanto il club deve loro, e possono pagare. Il rendiconto non si può più modificare, a meno di riaprirlo.',
  'Cancel': 'Annulla',
  'Close': 'Chiudi',
  'Reopen the budget?': 'Riaprire il rendiconto?',
  'Its amounts are taken out of the club balance until you close it again. Payments already made stay.':
      'I suoi importi vengono tolti dal saldo del club finché non lo chiudi di nuovo. I pagamenti già fatti restano.',
  'Reopen': 'Riapri',
  'budget {0}': 'rendiconto {0}',
  'Leave without saving?': 'Uscire senza salvare?',
  'Stay': 'Resta',
  'Leave': 'Esci',
  'Budget · {0}': 'Rendiconto · {0}',
  'Download PDF': 'Scarica PDF',
  'Changes not saved: they are lost if you reload the page.':
      'Modifiche non salvate: si perdono se ricarichi la pagina.',
  'No changes to save.': 'Nessuna modifica da salvare.',
  'Save changes': 'Salva modifiche',
  'Closed#budget': 'Chiuso',
  'Closed on {0}': 'Chiuso il {0}',
  'The totals are in the club balance: the families see them.':
      'I totali sono nel saldo del club: le famiglie li vedono.',
  'Only admins see it. Close it when the costs are final.':
      'Visibile solo agli admin. Chiudilo quando i costi sono definitivi.',
  'Close budget': 'Chiudi rendiconto',
  'Empty fields use the default shown in grey: the registration, or the FISO entry fee (– = not entered in that race). Travel and accommodation (0–1): 1 = all with the club, 0 = not with the club, e.g. 0.5 for half the trip.':
      "I campi vuoti usano il valore predefinito in grigio: l'iscrizione o la quota gara FISO (– = non iscritto a quella gara). Viaggio e alloggio (0–1): 1 = tutto con il club, 0 = non con il club, ad es. 0,5 per metà trasferta.",
  'People are grouped and coloured by the place they leave from: the registration, or the postcode of their address. People not travelling with the club are at the end, without colour.':
      "Le persone sono raggruppate e colorate per luogo di partenza: dall'iscrizione o dal CAP dell'indirizzo. Chi non viaggia con il club è in fondo, senza colore.",
  'Cars: {0}': 'Auto: {0}',
  'Accommodation: {0}': 'Alloggio: {0}',
  'Entry fees: {0}': 'Quote gara: {0}',
  'Add block': 'Aggiungi blocco',
  'A block is another cost, e.g. a dinner: what the club and the people paid for it is shared by weight.':
      'Un blocco è un altro costo, ad es. una cena: quanto hanno pagato il club e le persone viene diviso in base al peso.',
  'Nobody registered yet.': 'Ancora nessun iscritto.',
  'Waiver from the club': 'Contributo del club',
  'Given to each person with the right for the club waiver: juniors, unless changed in the profile. A new amount here replaces all the waivers typed in the table.':
      'Dato a ogni persona con diritto al contributo del club: i giovani, se non modificato nel profilo. Un nuovo importo qui sostituisce tutti i contributi scritti nella tabella.',
  '× {0} with the right': '× {0} con diritto',
  'Cars': 'Auto',
  "Every person whose car drove athletes. The car's cost is paid back to its owner and shared among the people leaving from the same place by their travel share.":
      "Ogni persona la cui auto ha trasportato atleti. Il costo dell'auto viene rimborsato al proprietario e diviso tra chi parte dallo stesso luogo, in base alla quota di viaggio.",
  "Every person whose car drove athletes. The car's cost is paid back to its owner and shared among everyone by their travel share.":
      "Ogni persona la cui auto ha trasportato atleti. Il costo dell'auto viene rimborsato al proprietario e diviso tra tutti in base alla quota di viaggio.",
  'No car yet: tick "Car" in the table above.':
      'Ancora nessuna auto: spunta "Auto" nella tabella sopra.',
  'Accommodation': 'Alloggio',
  'Add accommodation': 'Aggiungi alloggio',
  'Shared among everyone by their accommodation share. If a person paid, the amount goes under "Owed: accom." in their row.':
      "Diviso tra tutti in base alla quota di alloggio. Se ha pagato una persona, l'importo va in \"Riceve: alloggio\" nella sua riga.",
  '{0}: cars {1}': '{0}: auto {1}',
  ' – nobody to share them: all travel shares are 0':
      ' – nessuno tra cui dividerle: tutte le quote di viaggio sono 0',
  ' ÷ {0} travel shares = {1}': ' ÷ {0} quote di viaggio = {1}',
  'Name': 'Nome',
  'cancelled late': 'annullata in ritardo',
  'not registered': 'senza iscrizione',
  'Class': 'Categoria',
  'Due:\nentry fee': 'Paga:\nquota gara',
  'Due: entry fee': 'Paga: quota gara',
  'Owed:\nwaiver': 'Riceve:\ncontributo',
  'Leaves\nfrom': 'Parte\nda',
  'Travel\n0–1': 'Viaggio\n0–1',
  'Car': 'Auto',
  'Due:\ntravel': 'Paga:\nviaggio',
  'Owed:\ncar': 'Riceve:\nauto',
  'Accom.\n0–1': 'Alloggio\n0–1',
  'Due:\naccom.': 'Paga:\nalloggio',
  'Owed:\naccom.': 'Riceve:\nalloggio',
  'Due:\nother': 'Paga:\naltro',
  'Owed:\nother': 'Riceve:\naltro',
  'Change {0}': 'Modifica {0}',
  'Rename': 'Rinomina',
  'Owed:': 'Riceve:',
  'Weight\n0–1': 'Peso\n0–1',
  'Due:': 'Paga:',
  'Name, e.g. Dinner': 'Nome, ad es. Cena',
  'Rename block': 'Rinomina blocco',
  'Remove {0}?': 'Togliere {0}?',
  'Its amounts and weights are removed.': 'I suoi importi e pesi vengono tolti.',
  'Club': 'Club',
  'Paid:\nentry fees': 'Pagato:\nquote gara',
  'Paid:\naccom.': 'Pagato:\nalloggio',
  'Paid:': 'Pagato:',
  'Paid:\nother': 'Pagato:\naltro',
  'Paid\nin total': 'Pagato\nin totale',
  'Back from\nthe people': 'Recuperato\ndalle persone',
  'Waivers\ngiven': 'Contributi\ndati',
  'Cost for\nthe club': 'Costo per\nil club',
  'entry fees {0}': 'quote gara {0}',
  'travel {0}': 'viaggio {0}',
  'accommodation {0}': 'alloggio {0}',
  'other {0}': 'altro {0}',
  'Expenses: {0} = {1}': 'Spese: {0} = {1}',
  'Paid in the end by: people {0} + club {1} = {2}':
      'Pagato alla fine da: persone {0} + club {1} = {2}',
  '{0} is left to the club because nobody shares it: check the 0–1 columns.':
      '{0} restano a carico del club perché nessuno li divide: controlla le colonne 0–1.',
  'Choose a person…': 'Scegli una persona…',
  'Who paid?': 'Chi ha pagato?',
  'Car of': 'Auto di',
  'Km': 'Km',
  '€ per km': '€ al km',
  'Fuel €': 'Carburante €',
  'Highway €': 'Autostrada €',
  'Other €': 'Altro €',
  'Car total': 'Totale auto',
  'Total cost €': 'Costo totale €',
  'Paid by': 'Pagato da',
  'e.g. Hotel Roma, 2 nights': 'ad es. Hotel Roma, 2 notti',
  'Owes the club': 'Deve al club',
  'The club owes them': 'Il club gli deve',

  // ---- lib/screens/club_picker_screen.dart
  'New club': 'Nuovo club',
  'Club name': 'Nome del club',
  'Next': 'Avanti',
  'My clubs': 'I miei club',
  'Sign out': 'Esci',
  'Your login is not connected to a club yet. Ask your club admin for your personal link and open it.':
      'Il tuo account non è ancora collegato a un club. Chiedi il tuo link personale a un admin del club e aprilo.',
  'Admin': 'Admin',
  'Member': 'Socio',
  'Create a new club': 'Crea un nuovo club',

  // ---- lib/screens/family_detail_screen.dart
  'Rename family': 'Rinomina famiglia',
  'Family name': 'Nome della famiglia',
  'Delete the family {0}?': 'Eliminare la famiglia {0}?',
  'The family is empty.': 'La famiglia è vuota.',
  '{0} was the last person in it.': "{0} era l'ultima persona della famiglia.",
  'Disconnect the login of {0}?': "Scollegare l'account di {0}?",
  'That account loses access to this profile and to its children. The profile, registrations and balance stay. You can then send a new link.':
      "L'account perde l'accesso a questo profilo e ai suoi figli. Profilo, iscrizioni e saldo restano. Poi puoi inviare un nuovo link.",
  'Disconnect': 'Scollega',
  'Login connected': 'Account collegato',
  'Link created, not used yet': 'Link creato, non ancora usato',
  'No login': 'Nessun account',
  "doesn't take part in activities": 'non partecipa alle attività',
  'sex or birth year missing': 'sesso o anno di nascita mancante',
  'Move to another family': "Sposta in un'altra famiglia",
  'Disconnect login': 'Scollega account',
  'Create a new login link': 'Crea un nuovo link di accesso',
  'Create login link': 'Crea link di accesso',
  'Delete family': 'Elimina famiglia',
  'Parents can see and register every child in this family once their login is connected.':
      'I genitori possono vedere e iscrivere tutti i figli di questa famiglia quando il loro account è collegato.',

  // ---- lib/screens/family_screen.dart
  'Thank you! The club will confirm your payment.':
      'Grazie! Il club confermerà il tuo pagamento.',
  'SI card of {0}': 'SI card di {0}',
  'Your login is not connected to a profile yet. Ask your club admin for your personal link.':
      'Il tuo account non è ancora collegato a un profilo. Chiedi il tuo link personale a un admin del club.',
  'Something else to correct? Ask your club admin.':
      "Qualcos'altro da correggere? Chiedi a un admin del club.",
  'Family balance': 'Saldo della famiglia',
  'To pay: {0}': 'Da pagare: {0}',
  'Credit: {0}': 'Credito: {0}',
  'All settled': 'Tutto in regola',
  'Payments waiting for the club to confirm: {0}':
      'Pagamenti in attesa di conferma dal club: {0}',
  'You can pay now, or leave it on your balance for the next activities.':
      "Puoi pagare ora o lasciare l'importo nel saldo per le prossime attività.",
  "I've paid": 'Ho pagato',
  'Enter the amounts as numbers, e.g. 25.50':
      'Inserisci gli importi come numeri, ad es. 25,50',
  'Enter how much you paid.': 'Inserisci quanto hai pagato.',
  'How much did you pay for each person? The club checks and confirms it.':
      'Quanto hai pagato per ogni persona? Il club controlla e conferma.',
  'e.g. bank transfer on 12/03, Satispay': 'ad es. bonifico del 12/03, Satispay',
  'Send': 'Invia',
  'Balance of {0}': 'Saldo di {0}',
  'Nothing yet.': 'Ancora niente.',
  ' · waiting for the club to confirm': ' · in attesa di conferma dal club',
  ' · not accepted by the club': ' · non accettato dal club',
  "Doesn't take part in activities": 'Non partecipa alle attività',
  'Born {0}': 'Anno di nascita {0}',
  'Tel. {0}': 'Tel. {0}',
  'Medical certificate until {0}': 'Certificato medico valido fino al {0}',
  'To pay {0}': 'Da pagare {0}',
  'Credit {0}': 'Credito {0}',
  'Settled': 'In regola',
  ' · pending {0}': ' · in attesa {0}',
  'Edit profile': 'Modifica profilo',
  'Change SI card': 'Cambia SI card',
  'Give {0} a login': 'Crea un accesso per {0}',

  // ---- lib/screens/fiso_import_screen.dart
  '{0} drafts created.': 'Bozze create: {0}',
  'Cancelled, already held or not confirmed by FISO':
      'Annullata, già svolta o non confermata dalla FISO',
  'Already imported': 'Già importata',
  'Already imported, but with the date {0}. Change it in the activity.':
      "Già importata, ma con la data {0}. Cambiala nell'attività.",
  'No level': 'Senza livello',
  'Level {0}': 'Livello {0}',
  'format not recognised: set it in the draft':
      'formato non riconosciuto: impostalo nella bozza',
  '1. Open https://www.fiso.it/gare\n2. Filter: C-O, the year and the levels you want (e.g. 3° and 4° livello, or 1° and 2° for your region); tap Applica\n3. Tap "Scarica in formato csv"\n4. Choose the downloaded file here. For other levels or regions, download another file and import it too: races already imported are skipped.':
      "1. Apri https://www.fiso.it/gare\n2. Filtra: C-O, l'anno e i livelli che vuoi (ad es. 3° e 4° livello, oppure 1° e 2° per la tua regione); tocca Applica\n3. Tocca \"Scarica in formato csv\"\n4. Scegli qui il file scaricato. Per altri livelli o regioni, scarica un altro file e importa anche quello: le gare già importate vengono saltate.",
  'Choose file': 'Scegli file',
  'The file has no C-O races.': 'Il file non contiene gare C-O.',
  'Create {0} drafts': 'Crea bozze ({0})',

  // ---- lib/screens/home_screen.dart
  'Notifications': 'Notifiche',
  'View as a member': 'Vedi come socio',
  'You see the app as a member. What you register or change is real.':
      "Vedi l'app come un socio. Le iscrizioni e le modifiche che fai sono reali.",
  'Back to admin': 'Torna ad admin',
  'Activities': 'Attività',
  'Manage': 'Gestione',

  // ---- lib/screens/invite_screen.dart
  'Try again': 'Riprova',
  'This link has already been used or is no longer valid. If you have connected your login, just sign in. Otherwise ask your club admin for a new link.':
      'Questo link è già stato usato o non è più valido. Se hai già collegato il tuo account, accedi e basta. Altrimenti chiedi un nuovo link a un admin del club.',
  'Continue': 'Continua',
  'Are you {0}?': 'Sei {0}?',
  'This connects {0} to the profile of {1} in {2}.':
      'Questo collega {0} al profilo di {1} in {2}.',
  'your login': 'il tuo account',
  'Yes, connect': 'Sì, collega',
  'Use a different account': 'Usa un altro account',
  'Not now': 'Non ora',

  // ---- lib/screens/manage_screen.dart
  'New family': 'Nuova famiglia',
  'Create': 'Crea',
  'Find a person': 'Trova una persona',
  'Payment from {0}': 'Pagamento di {0}',
  'Amount received (€)': 'Importo ricevuto (€)',
  'Record': 'Registra',
  'Payment received': 'Pagamento ricevuto',
  'Make {0} an admin?': 'Rendere {0} admin?',
  'Remove admin rights from {0}?': 'Togliere i diritti di admin a {0}?',
  'Confirm': 'Conferma',
  'Remove {0} from the club?': 'Togliere {0} dal club?',
  'This login leaves the club and loses access to its profiles. The profiles and their registrations stay: you can send a new login link later.':
      "Questo account lascia il club e perde l'accesso ai suoi profili. I profili e le iscrizioni restano: più avanti puoi inviare un nuovo link di accesso.",
  'Rename the club': 'Rinomina il club',
  'Payments to approve ({0})': 'Pagamenti da approvare ({0})',
  'Record a payment': 'Registra un pagamento',
  'Nothing to approve.': 'Niente da approvare.',
  'Reject': 'Rifiuta',
  'Approve': 'Approva',
  'Families ({0})': 'Famiglie ({0})',
  'Create a family, add its parents and children, then send each person their login link.':
      'Crea una famiglia, aggiungi genitori e figli, poi invia a ogni persona il suo link di accesso.',
  'Nobody added yet': 'Ancora nessuno',
  'Connected logins ({0})': 'Account collegati ({0})',
  'You': 'Tu',
  'Remove admin rights': 'Togli i diritti di admin',
  'Make admin': 'Rendi admin',
  'Remove from the club': 'Togli dal club',
  'Reports': 'Report',
  'Balances': 'Saldi',
  "Everyone's balance, family by family": 'Il saldo di tutti, famiglia per famiglia',
  'Export the balances': 'Esporta i saldi',
  'Balance entries': 'Movimenti',
  'Every fee, payment and expense, for Excel': 'Ogni quota, pagamento e spesa, per Excel',
  'Export the balance entries': 'Esporta i movimenti',

  // ---- lib/screens/notifications_screen.dart
  'Permission was not given. Allow notifications for the browser in the phone settings, then try again.':
      'Permesso non concesso. Consenti le notifiche per il browser nelle impostazioni del telefono, poi riprova.',
  'Notifications on this device': 'Notifiche su questo dispositivo',
  'One moment… the first time this can take a minute':
      'Un momento… la prima volta può volerci un minuto',
  'Also when the app is closed': "Anche quando l'app è chiusa",
  'Notifications are blocked': 'Le notifiche sono bloccate',
  'Allow them for this site in the settings of the browser or phone, then open the app again.':
      "Consentile per questo sito nelle impostazioni del browser o del telefono, poi riapri l'app.",
  'Get notifications on this iPhone or iPad': 'Ricevi le notifiche su questo iPhone o iPad',
  'In Safari tap Share → Add to Home Screen, open MyOclub from there and come back to this page.':
      'In Safari tocca Condividi → Aggiungi alla schermata Home, apri MyOclub da lì e torna a questa pagina.',
  'No notifications on this device': 'Nessuna notifica su questo dispositivo',
  'You find the messages here when you open the app.':
      "Trovi i messaggi qui quando apri l'app.",
  'When registration opens, and the day before it closes':
      "All'apertura delle iscrizioni e il giorno prima della chiusura",
  'No messages yet.': 'Ancora nessun messaggio.',

  // ---- lib/screens/registration_form_screen.dart
  'Category *': 'Categoria *',
  'e.g. {0}': 'ad es. {0}',
  'Sex or birth year is missing in the profile of {0}, so the age categories are not available. Ask your club admin to add it.':
      "Nel profilo di {0} manca il sesso o l'anno di nascita, quindi le categorie per età non sono disponibili. Chiedi a un admin del club di aggiungerlo.",
  'This activity has no category for {0}.': 'Questa attività non ha una categoria per {0}.',
  '{0} (age category)': "{0} (categoria d'età)",
  'Choose a category first.': 'Scegli prima una categoria.',
  'Please answer: {0}': 'Rispondi a: {0}',
  'Taking part?': 'Partecipa?',
  "Visible to everyone under \"Who's coming\"": 'Visibile a tutti in "Chi viene"',
  'Note for the {0} Direttivo only': 'Nota solo per il Direttivo di {0}',
  'Only the club admins can read it': 'La leggono solo gli admin del club',

  // ---- lib/screens/reset_password_screen.dart
  'If this email has an account, a code is on its way.':
      'Se questa email ha un account, il codice è in arrivo.',
  'Password changed.': 'Password cambiata.',
  'Reset password': 'Reimposta password',
  'Enter the code from the email and choose a new password. Check the spam folder too.':
      'Inserisci il codice ricevuto via email e scegli una nuova password. Controlla anche lo spam.',
  'We send a code to your login email.': 'Inviamo un codice alla tua email di accesso.',
  'Enter a valid email': "Inserisci un'email valida",
  'Code from the email': 'Codice ricevuto via email',
  'Enter the code': 'Inserisci il codice',
  'New password': 'Nuova password',
  'At least 8 characters': 'Almeno 8 caratteri',
  'Save new password': 'Salva nuova password',
  'Send code': 'Invia codice',
  'Send a new code': 'Invia un nuovo codice',
  'I already have a code': 'Ho già un codice',

  // ---- lib/screens/sign_in_screen.dart
  'Account created. Check your email to confirm it, then sign in here to finish.':
      "Account creato. Conferma tramite l'email che hai ricevuto, poi accedi qui per finire.",
  "You're invited to {0} as {1}": 'Hai un invito per {0} come {1}',
  'Password': 'Password',
  'Create account': 'Crea account',
  'Sign in': 'Accedi',
  'I already have an account': 'Ho già un account',
  'New here? Create an account': 'Prima volta qui? Crea un account',
  'Forgot password?': 'Password dimenticata?',

  // ---- lib/screens/trip_detail_screen.dart
  'Registration has closed. The costs the club has already paid will be charged.':
      'Le iscrizioni sono chiuse. Verranno addebitati i costi già pagati dal club.',
  'All races of the trip are cancelled too.':
      'Vengono annullate anche tutte le gare della trasferta.',
  'Export the people on the trip': 'Esporta le persone della trasferta',
  'Edit trip': 'Modifica trasferta',
  'Races': 'Gare',
  'No races yet.': 'Ancora nessuna gara.',
  '{0} running': 'In gara: {0}',
  'Trip · {0}': 'Trasferta · {0}',
  'Registration opens {0}': 'Iscrizioni dal {0}',
  "Doesn't run": 'Non corre',
  "{0} don't run": 'Non corrono: {0}',
  'Nobody': 'Nessuno',

  // ---- lib/screens/trip_editor_screen.dart
  'Delete trip?': 'Eliminare la trasferta?',
  'The registrations for the trip are deleted. The races stay, as single competitions, with their registrations.':
      'Le iscrizioni alla trasferta vengono eliminate. Le gare restano, come gare singole, con le loro iscrizioni.',
  'Back to the default': 'Torna al valore predefinito',
  'New trip': 'Nuova trasferta',
  'Delete trip': 'Elimina trasferta',
  'A trip groups the races of one journey. People register once, answer the questions below and choose the races they run.':
      'Una trasferta raggruppa le gare di un viaggio. Ci si iscrive una volta sola, si risponde alle domande qui sotto e si scelgono le gare da correre.',
  'e.g. Coppa Italia 1+2 – Abruzzo': 'ad es. Coppa Italia 1+2 – Abruzzo',
  'Travel, accommodation, programme…': 'Viaggio, alloggio, programma…',
  'Also the status of its races': 'Vale anche per le sue gare',
  'As soon as the trip is published': 'Appena la trasferta è pubblicata',
  'Automatic: 9 days before the first race': 'Automatica: 9 giorni prima della prima gara',
  'Automatic: {0} (from the first race)': 'Automatica: {0} (dalla prima gara)',
  'Add existing': 'Aggiungi esistenti',
  'New race': 'Nuova gara',
  'No races yet. Add imported FISO races, or create a new one.':
      'Ancora nessuna gara. Aggiungi gare FISO importate o creane una nuova.',
  'Take out of the trip': 'Togli dalla trasferta',
  'Add races': 'Aggiungi gare',
  'No upcoming competition outside a trip.':
      'Nessuna gara in programma fuori da una trasferta.',
  'Add': 'Aggiungi',

  // ---- lib/screens/trip_registration_screen.dart
  'Choose a category for {0}.': 'Scegli una categoria per {0}.',
  'Sex or birth year is missing in the profile of {0}: ask your club admin to add it.':
      "Nel profilo di {0} manca il sesso o l'anno di nascita: chiedi a un admin del club di aggiungerlo.",
  'This race has no category for {0}.': 'Questa gara non ha una categoria per {0}.',

  // ---- lib/ui/budget_pdf.dart
  ' (cancelled late)': ' (annullata in ritardo)',
  ' (not registered)': ' (senza iscrizione)',
  'Total > 0: owes the club. Total < 0: the club owes them.':
      'Totale > 0: deve al club. Totale < 0: il club deve alla persona.',
  'Waiver from the club: € {0}.': 'Contributo del club: € {0}.',
  'Other: see the next table.': 'Altro: vedi la tabella seguente.',
  'Class {0}': 'Categoria {0}',
  'Due: entry fee {0}': 'Paga: quota gara {0}',
  'Owed: waiver': 'Riceve: contributo',
  'Travel 0–1': 'Viaggio 0–1',
  'Due: travel': 'Paga: viaggio',
  'Owed: car': 'Riceve: auto',
  'Accom. 0–1': 'Alloggio 0–1',
  'Due: accom.': 'Paga: alloggio',
  'Owed: accom.': 'Riceve: alloggio',
  'Due: other': 'Paga: altro',
  'Owed: other': 'Riceve: altro',
  'Other costs': 'Altri costi',
  'Other costs (continued)': 'Altri costi (continua)',
  'Owed: {0}': 'Riceve: {0}',
  'Weight 0–1': 'Peso 0–1',
  'Due: {0}': 'Paga: {0}',
  'Expenses {0} = people {1} + club {2}': 'Spese {0} = persone {1} + club {2}',
  'Paid: entry fees': 'Pagato: quote gara',
  'Paid: accom.': 'Pagato: alloggio',
  'Paid: {0}': 'Pagato: {0}',
  'Paid: other': 'Pagato: altro',
  'Paid in total': 'Pagato in totale',
  'Back from the people': 'Recuperato dalle persone',
  'Waivers given': 'Contributi dati',
  'Cost for the club': 'Costo per il club',
  'Fuel': 'Carburante',
  'Highway': 'Autostrada',
  'Total cost': 'Costo totale',
  '{0} – Budget: {1}': '{0} – Rendiconto: {1}',
  '{0} · made on {1} · amounts in €': '{0} · creato il {1} · importi in €',

  // ---- lib/ui/budget_result.dart
  "It is in your balance (Family tab): pay it there with \"I've paid\", or leave it for the next activities.":
      'È nel tuo saldo (scheda Famiglia): paga lì con "Ho pagato" o lascialo per le prossime attività.',

  // ---- lib/ui/family_picker.dart
  'Move {0} to': 'Sposta {0} in',
  'Family, or the name of someone in it': 'Famiglia, o nome di chi ne fa parte',
  'A new family': 'Una nuova famiglia',
  'No family found.': 'Nessuna famiglia trovata.',
  'Nobody yet': 'Ancora nessuno',

  // ---- lib/ui/helpers.dart
  'Login link for {0}': 'Link di accesso per {0}',
  'Send this link only to {0}. It works once and is valid for 14 days. Any earlier link no longer works.':
      'Invia questo link solo a {0}. Funziona una volta sola e vale 14 giorni. I link precedenti non funzionano più.',
  'Copy link': 'Copia link',
  'Link copied.': 'Link copiato.',
  'Delete': 'Elimina',

  // ---- lib/ui/person_picker.dart
  'Register someone': 'Iscrivi una persona',
  'Name or surname': 'Nome o cognome',
  'Nobody found. People from outside the club are added first under Manage.':
      'Nessuno trovato. Le persone esterne al club vanno prima aggiunte in Gestione.',

  // ---- lib/ui/report_export.dart
  'Export': 'Esporta',
  'Download CSV (Excel)': 'Scarica CSV (Excel)',

  // ---- lib/ui/travel_questions.dart
  'Say how many places there are in your car.': 'Indica quanti posti ci sono nella tua auto.',
  'Travelling with the club?': 'Viaggio con il club?',
  'Where do you leave from?': 'Da dove parti?',
  'Proposed from the address in the profile': "Proposto in base all'indirizzo nel profilo",
  'Can you put your car?': 'Puoi mettere la tua auto?',
  'How many places on your car (including you)? *':
      'Quanti posti nella tua auto (te compreso)? *',
  'Accommodation with the club?': 'Alloggio con il club?',
  'Add questions about travel?': 'Aggiungere le domande sul viaggio?',
  'Travelling with the club and where from (not in trainings and events); for parents also their car and its places':
      "Viaggio con il club e luogo di partenza (non per allenamenti ed eventi); per i genitori anche l'auto e i suoi posti",
  'Add questions about accommodation?': "Aggiungere le domande sull'alloggio?",

  // ---- lib/screens – language of the club
  'Language': 'Lingua',
  'Language of the club': 'Lingua del club',
  'Everyone in the club sees the app and gets its messages in this language':
      "Tutti nel club vedono l'app e ricevono i messaggi in questa lingua",

  // ---- lib/ui/push.dart
  'The notification service does not answer. Try again later.':
      'Il servizio di notifica non risponde. Riprova più tardi.',

  // ---- Error messages of the database (supabase/migrations) and of the login
  'Activity not found': 'Attività non trovata',
  'Athlete belongs to another club': "L'atleta appartiene a un altro club",
  'Choose a category': 'Scegli una categoria',
  'Event not found': 'Evento non trovato',
  'Invalid or expired code': 'Codice non valido o scaduto',
  'Only club admins can close a budget':
      'Solo gli admin del club possono chiudere un rendiconto',
  'Only club admins can create invites': 'Solo gli admin del club possono creare inviti',
  'Only club admins can delete a person':
      'Solo gli admin del club possono eliminare una persona',
  'Only club admins can delete the club': 'Solo gli admin del club possono eliminare il club',
  'Only club admins can disconnect a login':
      'Solo gli admin del club possono scollegare un account',
  'Only club admins can remove a login':
      'Solo gli admin del club possono togliere un account',
  'Only club admins can reopen a budget':
      'Solo gli admin del club possono riaprire un rendiconto',
  'Only the platform owner can create clubs':
      'Solo il proprietario della piattaforma può creare club',
  'Please sign in first': 'Prima accedi',
  'Registration has not opened yet': 'Le iscrizioni non sono ancora aperte',
  'Registration is closed': 'Le iscrizioni sono chiuse',
  'Registration is not open for this activity':
      'Le iscrizioni a questa attività non sono aperte',
  'Registration is not open for this event': 'Le iscrizioni a questo evento non sono aperte',
  'Registration is not open for this trip':
      'Le iscrizioni a questa trasferta non sono aperte',
  'Registration not found': 'Iscrizione non trovata',
  'relation must be self or guardian': 'La relazione deve essere self o guardian',
  'Say whether you stay in the club accommodation': "Indica se usi l'alloggio del club",
  'Say whether you travel and stay with the club': 'Indica se viaggi e alloggi con il club',
  'Say whether you travel with the club': 'Indica se viaggi con il club',
  'Sign in first': 'Prima accedi',
  'The activity is already completed': "L'attività è già conclusa",
  'The event is already over': "L'evento è già finito",
  'The name does not match': 'Il nome non corrisponde',
  'The trip belongs to another club': 'La trasferta appartiene a un altro club',
  'The trip is already completed': 'La trasferta è già conclusa',
  'This activity is full': 'Questa attività è al completo',
  'This athlete cannot run in category {0} in this race':
      'Questo atleta non può correre nella categoria {0} in questa gara',
  'This browser is not supported for notifications':
      'Questo browser non supporta le notifiche',
  'This budget is already closed': 'Questo rendiconto è già chiuso',
  'This budget is not closed': 'Questo rendiconto non è chiuso',
  'This link is no longer valid. Ask for a new one.':
      'Questo link non è più valido. Chiedine uno nuovo.',
  'This person already has a login': 'Questa persona ha già un account',
  'This person belongs to another club': 'Questa persona appartiene a un altro club',
  'This person has entries in the club balance and cannot be deleted':
      'Questa persona ha movimenti nel saldo del club e non può essere eliminata',
  'This profile already has a login': 'Questo profilo ha già un account',
  'This race is not part of the trip': 'Questa gara non fa parte della trasferta',
  'This race is part of a trip: change the trip registration':
      "Questa gara fa parte di una trasferta: modifica l'iscrizione alla trasferta",
  'This race is part of a trip: register for the trip':
      'Questa gara fa parte di una trasferta: iscriviti alla trasferta',
  'This registration is not active': 'Questa iscrizione non è attiva',
  'Trip not found': 'Trasferta non trovata',
  'You already have your own athlete profile in this club':
      'Hai già un tuo profilo atleta in questo club',
  'You are not a member of this club': 'Non fai parte di questo club',
  'You cannot answer for this person': 'Non puoi rispondere per questa persona',
  'You cannot cancel this registration': 'Non puoi annullare questa iscrizione',
  'You cannot change this SI card': 'Non puoi cambiare questa SI card',
  'You cannot create a link for this person': 'Non puoi creare un link per questa persona',
  'You cannot manage this athlete': 'Non puoi gestire questo atleta',
  'You cannot register this athlete': 'Non puoi iscrivere questo atleta',
  'You cannot register this person': 'Non puoi iscrivere questa persona',
  'You cannot remove yourself': 'Non puoi togliere te stesso',
  'You cannot see this athlete': 'Non puoi vedere questo atleta',
  'Your account is already connected to another profile in this club. Sign out and use a different account for this link.':
      'Il tuo account è già collegato a un altro profilo in questo club. Esci e usa un altro account per questo link.',
  'Invalid login credentials': 'Email o password errate',
  'Email not confirmed': 'Email non ancora confermata: apri il link che hai ricevuto',
  'User already registered': 'Questa email ha già un account',
  'Token has expired or is invalid': 'Il codice è scaduto o non è valido',
  'New password should be different from the old password.':
      'La nuova password deve essere diversa da quella vecchia.',
  'For security purposes, you can only request this after {0} seconds.':
      'Per sicurezza, puoi chiederlo di nuovo tra {0} secondi.',
  'email rate limit exceeded': 'Troppe email inviate. Riprova più tardi.',
};
