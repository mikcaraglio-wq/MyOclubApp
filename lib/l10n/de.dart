/// German texts. The key is the English text written in the app: see tr() in
/// l10n.dart. {0}, {1}… are values put in by the app. A text used in several
/// screens is listed once, under the first file that uses it.
const german = <String, String>{
  // ---- lib/data/activity_models.dart
  'Competition': 'Wettkampf',
  'Training': 'Training',
  'Camp': 'Trainingslager',
  'Event': 'Veranstaltung',
  'Other': 'Andere',
  'Draft (only admins see it)': 'Entwurf (nur für Admins sichtbar)',
  'Open for registration': 'Anmeldung offen',
  'Registration closed': 'Anmeldung geschlossen',
  'Completed': 'Abgeschlossen',
  'Archived': 'Archiviert',
  'Other race': 'Anderer Wettkampf',
  'Sprint': 'Sprint',
  'Middle': 'Mitteldistanz',
  'Long': 'Langdistanz',
  'Relay': 'Staffel',
  'Sprint relay': 'Sprintstaffel',
  'Level': 'Niveau',
  'Course': 'Bahn',
  'Colours of the national races': 'Farben der nationalen Wettkämpfe',
  'Taking part': 'Nimmt teil',
  'Not taking part': 'Nimmt nicht teil',
  'Not taking part (cancelled late)': 'Nimmt nicht teil (zu spät abgesagt)',
  'Yes / no': 'Ja / nein',
  'Single choice': 'Einzelauswahl',
  'Multiple choice': 'Mehrfachauswahl',
  'Free text': 'Freier Text',
  'Number': 'Zahl',
  'Registered': 'Angemeldet',
  'Cancelled': 'Abgemeldet',
  'Cancelled late': 'Zu spät abgemeldet',
  'Took part': 'Hat teilgenommen',
  'Did not show up': 'Nicht erschienen',
  'Just coming along': 'Nur dabei',
  'Yes': 'Ja',
  'No': 'Nein',

  // ---- lib/data/budget_models.dart
  'Entry fee {0}': 'Startgeld {0}',
  'Travel {0}': 'Fahrt {0}',
  'Accommodation {0}': 'Unterkunft {0}',
  'Other {0}': 'Sonstiges {0}',
  'Waiver − {0}': 'Vereinszuschuss − {0}',
  'Your car − {0}': 'Dein Auto − {0}',
  'Accommodation you paid − {0}': 'Von dir bezahlte Unterkunft − {0}',
  '{0} you paid − {1}': '{0}: von dir bezahlt − {1}',
  'Other − {0}': 'Sonstiges − {0}',

  // ---- lib/data/fiso_calendar.dart
  'Organiser: {0}\nImported from the FISO calendar. Start time to be confirmed.':
      'Veranstalter: {0}\nAus dem FISO-Kalender importiert. Startzeit noch zu bestätigen.',
  'This is not a FISO calendar file.': 'Das ist keine Datei des FISO-Kalenders.',
  'Line {0} of the file cannot be read.': 'Zeile {0} der Datei ist nicht lesbar.',

  // ---- lib/data/models.dart
  'Club athlete, competitive': 'Vereinsmitglied, Wettkampfsport',
  'Club athlete, non-competitive': 'Vereinsmitglied, Breitensport',
  'To pay': 'Zu zahlen',
  'Late cancellation': 'Späte Abmeldung',
  'Waiver': 'Vereinszuschuss',
  'Discount': 'Rabatt',
  'Payment': 'Zahlung',
  'Refund': 'Rückerstattung',
  'Credit': 'Guthaben',
  'Travel expense': 'Fahrtkosten',
  'Adjustment': 'Korrektur',

  // ---- lib/data/reports.dart
  'Surname': 'Nachname',
  'Name#first name': 'Vorname',
  'Year': 'Jahrgang',
  'Sex': 'Geschlecht',
  'FISO card': 'FISO-Nummer',
  'SI card': 'SI-Card',
  'Travels with the club': 'Fährt mit dem Verein',
  'Leaves from': 'Abfahrt',
  'Places in their car': 'Plätze im eigenen Auto',
  'Accommodation with the club': 'Unterkunft mit dem Verein',
  'yes': 'ja',
  'no': 'nein',
  '{0} taking part': 'Dabei: {0}',
  '{0} registered': 'Angemeldet: {0}',
  '{0} just coming along': 'Nur dabei: {0}',
  'Category': 'Kategorie',
  'Note': 'Bemerkung',
  'Direttivo note': 'Bemerkung für den Vorstand',
  '{0} people': 'Personen: {0}',
  '{0} – balances': '{0} – Saldi',
  '{0} · amounts in € · > 0 owes the club, < 0 credit · total {1}':
      '{0} · Beträge in € · > 0 schuldet dem Verein, < 0 Guthaben · gesamt {1}',
  'Family': 'Familie',
  'Balance': 'Saldo',
  'Waiting for approval': 'Wartet auf Bestätigung',
  'approved': 'bestätigt',
  'waiting': 'wartet',
  'rejected': 'abgelehnt',
  '{0} – balance entries': '{0} – Buchungen',
  '{0} · amounts in € · > 0 owed to the club, < 0 paid or credit':
      '{0} · Beträge in € · > 0 dem Verein geschuldet, < 0 bezahlt oder Guthaben',
  'Date': 'Datum',
  'Person': 'Person',
  'Kind': 'Art',
  'Activity / trip': 'Aktivität / Reise',
  'Description': 'Beschreibung',
  'Amount': 'Betrag',
  'Status': 'Status',

  // ---- lib/data/repository.dart
  'The member view needs the database update 0017_member_view.sql.':
      'Die Mitgliederansicht braucht das Datenbank-Update 0017_member_view.sql.',

  // ---- lib/data/travel_models.dart
  'Cuneo/Borgo': 'Cuneo/Borgo',
  'Torino': 'Turin',
  'Puts their car': 'Stellt das eigene Auto',
  'Puts their car ({0})': 'Stellt das eigene Auto ({0})',
  'Own travel': 'Eigene Anreise',
  'Leaves from: {0}': 'Abfahrt: {0}',
  'Club accommodation': 'Vereinsunterkunft',
  'Own accommodation': 'Eigene Unterkunft',
  '1 place': '1 Platz',
  '{0} places': '{0} Plätze',
  '{0} travel with the club': 'Fahren mit dem Verein: {0}',
  '1 car': '1 Auto',
  '{0} cars': '{0} Autos',
  '{0} in club accommodation': 'In der Vereinsunterkunft: {0}',

  // ---- lib/screens/activities_screen.dart
  'Activity': 'Aktivität',
  'A competition, training, camp, event…':
      'Ein Wettkampf, Training, Trainingslager, eine Veranstaltung…',
  'Trip': 'Reise',
  'Several races on one journey, e.g. Coppa Italia 1+2':
      'Mehrere Wettkämpfe auf einer Reise, z. B. Coppa Italia 1+2',
  'New activity': 'Neue Aktivität',
  'Import FISO calendar': 'FISO-Kalender importieren',
  'No upcoming activities.': 'Keine anstehenden Aktivitäten.',
  'Recent': 'Vergangene',
  'Registration closes {0}': 'Anmeldung bis {0}',
  '{0} / {1} registered': 'Angemeldet: {0} / {1}',
  'Draft': 'Entwurf',
  'Closed': 'Geschlossen',
  'Not open': 'Nicht offen',
  'No races yet': 'Noch keine Wettkämpfe',

  // ---- lib/screens/activity_detail_screen.dart
  'Cancel {0}?': '{0} abmelden?',
  'Free cancellation is still possible.': 'Die Abmeldung ist noch kostenlos.',
  'The free cancellation deadline has passed. The costs the club has already paid will be charged.':
      'Die Frist für die kostenlose Abmeldung ist vorbei. Die Kosten, die der Verein schon bezahlt hat, werden berechnet.',
  'Keep': 'Behalten',
  'Cancel registration': 'Abmelden',
  'Budget': 'Abrechnung',
  'Registrations': 'Anmeldungen',
  'Edit activity': 'Aktivität bearbeiten',
  'Registration': 'Anmeldung',
  'This race is part of a trip: register for the trip, and choose there the races you run.':
      'Dieser Wettkampf gehört zu einer Reise: Melde dich für die Reise an und wähle dort deine Wettkämpfe.',
  'Go to the trip': 'Zur Reise',
  'Add yourself or your children in the Family tab first.':
      'Füge zuerst dich oder deine Kinder im Tab Familie hinzu.',
  'Register someone else': 'Andere Person anmelden',
  "Who's coming ({0})": 'Wer kommt ({0})',
  'Nobody yet.': 'Noch niemand.',
  'Free cancellation until {0}': 'Kostenlose Abmeldung bis {0}',
  '{0} / {1} places taken': 'Belegte Plätze: {0} / {1}',
  'Registration not open': 'Anmeldung nicht offen',
  'No answer yet': 'Noch keine Antwort',
  'Not registered': 'Nicht angemeldet',
  'Edit': 'Bearbeiten',
  'Cancel#registration': 'Abmelden',
  'Register': 'Anmelden',
  'Answer': 'Antworten',
  'Change': 'Ändern',
  'Direttivo: {0}': 'Vorstand: {0}',

  // ---- lib/screens/activity_editor_screen.dart
  'Every question needs a text.': 'Jede Frage braucht einen Text.',
  '"{0}" needs at least two options.': '„{0}“ braucht mindestens zwei Optionen.',
  'Delete {0}?': '{0} löschen?',
  'The activity is deleted with all its registrations and answers. This cannot be undone.':
      'Die Aktivität wird mit allen Anmeldungen und Antworten gelöscht. Das lässt sich nicht rückgängig machen.',
  'Race categories': 'Wettkampfkategorien',
  'Kind of race': 'Art des Wettkampfs',
  'Not set': 'Nicht festgelegt',
  'Format': 'Format',
  'Choosing kind and format fills in the FISO categories':
      'Art und Format tragen die FISO-Kategorien ein',
  'FISO level': 'FISO-Stufe',
  'Decides the default entry fee in the budget':
      'Bestimmt das Standard-Startgeld in der Abrechnung',
  'No category list: members type any category':
      'Keine Kategorienliste: Mitglieder schreiben eine beliebige Kategorie',
  '{0} categories': 'Kategorien: {0}',
  'Categories': 'Kategorien',
  'Members choose among': 'Mitglieder wählen aus',
  'No list: members type any category':
      'Keine Liste: Mitglieder schreiben eine beliebige Kategorie',
  'Remove question?': 'Frage entfernen?',
  'Answers already given to this question will be deleted when you save.':
      'Schon gegebene Antworten auf diese Frage werden beim Speichern gelöscht.',
  'Remove': 'Entfernen',
  'Clear': 'Leeren',
  'Delete activity': 'Aktivität löschen',
  'Save': 'Speichern',
  'Details': 'Details',
  'Title *': 'Titel *',
  'Required': 'Pflichtfeld',
  "This race is part of a trip: status, registration dates and the registration form are the trip's.":
      'Dieser Wettkampf gehört zu einer Reise: Status, Anmeldefristen und Anmeldeformular sind die der Reise.',
  'Type': 'Art',
  'Location': 'Ort',
  'Dates': 'Termine',
  'Start': 'Beginn',
  'End': 'Ende',
  'Registration opens': 'Anmeldung ab',
  'Registration closes': 'Anmeldung bis',
  'Remind before registration closes': 'Erinnerung vor Anmeldeschluss',
  'The day before, to families that have not answered': 'Am Vortag, an Familien ohne Antwort',
  'Free cancellation until': 'Kostenlose Abmeldung bis',
  'Registration is open as soon as the training is published, and can be cancelled for free until it closes. For a more elaborate training, create a camp.':
      'Die Anmeldung ist offen, sobald das Training veröffentlicht ist, und bis zum Anmeldeschluss kostenlos stornierbar. Für ein aufwendigeres Training lege ein Trainingslager an.',
  'Maximum participants': 'Maximale Teilnehmerzahl',
  'Empty = no limit': 'Leer = keine Grenze',
  "People just coming along don't count": 'Wer nur dabei ist, zählt nicht',
  'Whole number above 0': 'Ganze Zahl über 0',
  'Registration form': 'Anmeldeformular',
  'Add question': 'Frage hinzufügen',
  'Taking part (yes or no) and notes are always asked.':
      'Teilnahme (ja oder nein) und Bemerkungen werden immer abgefragt.',
  'Category, SI card and notes are always asked.':
      'Kategorie, SI-Card und Bemerkungen werden immer abgefragt.',
  'Question': 'Frage',
  'Options': 'Optionen',
  'Separated by commas: A, B, C': 'Durch Kommas getrennt: A, B, C',
  'Count in summary': 'In der Übersicht zählen',
  'Show ': 'Anzeigen ',
  'always': 'immer',
  'only if "{0}" is': 'nur wenn „{0}“ gleich',
  'Default: ': 'Vorgabe: ',
  'none': 'keine',
  'Default (optional)': 'Vorgabe (optional)',
  'Options ticked by default, separated by commas':
      'Vorausgewählte Optionen, durch Kommas getrennt',

  // ---- lib/screens/admin_registrations_screen.dart
  'Total': 'Gesamt',
  'Registrations · {0}': 'Anmeldungen · {0}',
  'Export the registrations': 'Anmeldungen exportieren',
  'No category': 'Ohne Kategorie',
  'Summary': 'Übersicht',
  '{0} not taking part': 'Nicht dabei: {0}',
  '{0} cancelled late': 'Zu spät abgemeldet: {0}',
  '{0} cancelled in time': 'Rechtzeitig abgemeldet: {0}',
  'No answers': 'Keine Antworten',
  'People': 'Personen',
  'Athletes': 'Athleten',
  'Show not taking part ({0})': 'Nicht Teilnehmende zeigen ({0})',
  'Show cancelled ({0})': 'Abgemeldete zeigen ({0})',
  'Note: {0}': 'Bemerkung: {0}',
  'Direttivo note: {0}': 'Bemerkung für den Vorstand: {0}',
  '{0} on {1}': '{0} am {1}',

  // ---- lib/screens/athlete_form_screen.dart
  'The profile and all their registrations are deleted. A connected login loses access. This cannot be undone.':
      'Das Profil und alle Anmeldungen werden gelöscht. Ein verbundenes Konto verliert den Zugang. Das lässt sich nicht rückgängig machen.',
  'Add parent': 'Elternteil hinzufügen',
  'Add child': 'Kind hinzufügen',
  'Delete person': 'Person löschen',
  'Parent / adult': 'Elternteil / Erwachsene',
  'Child': 'Kind',
  'Takes part in activities': 'Nimmt an Aktivitäten teil',
  'Right for club waiver at competitions': 'Anspruch auf Vereinszuschuss bei Wettkämpfen',
  'Only admins see this. Yes for juniors (M/W20 or younger) unless you change it':
      'Nur für Admins sichtbar. Ja für Jugendliche (M/W20 oder jünger), wenn du es nicht änderst',
  'Membership': 'Mitgliedschaft',
  'First name': 'Vorname',
  'Decides the race categories': 'Bestimmt die Wettkampfkategorien',
  'Birth year': 'Geburtsjahr',
  'Check the year': 'Prüfe das Jahr',
  'Federation number (FISO)': 'Verbandsnummer (FISO)',
  'Address': 'Adresse',
  'Phone': 'Telefon',
  'Email': 'E-Mail',
  'For the club to write to; not the login email':
      'Für Nachrichten des Vereins; nicht die Login-E-Mail',
  'Check the email': 'Prüfe die E-Mail',
  'SI card number': 'SI-Card-Nummer',
  'Usual category': 'Übliche Kategorie',
  'Only used for activities without a category list':
      'Nur für Aktivitäten ohne Kategorienliste',
  'Medical certificate expiry': 'Ablauf des ärztlichen Attests',
  '{0} (expired)': '{0} (abgelaufen)',

  // ---- lib/screens/budget_screen.dart
  'Some values are not valid: check the fields in red.':
      'Einige Werte sind ungültig: Prüfe die roten Felder.',
  'Budget saved.': 'Abrechnung gespeichert.',
  'Close the budget?': 'Abrechnung abschließen?',
  'Each total is written into the club balance: the families see what they owe or what the club owes them, and can pay. The budget can no longer be changed unless you reopen it.':
      'Jeder Gesamtbetrag wird in den Vereinssaldo eingetragen: Die Familien sehen, was sie schulden oder was der Verein ihnen schuldet, und können zahlen. Die Abrechnung ist danach nur nach erneutem Öffnen änderbar.',
  'Cancel': 'Abbrechen',
  'Close': 'Schließen',
  'Reopen the budget?': 'Abrechnung wieder öffnen?',
  'Its amounts are taken out of the club balance until you close it again. Payments already made stay.':
      'Ihre Beträge werden aus dem Vereinssaldo entfernt, bis du sie wieder abschließt. Schon geleistete Zahlungen bleiben.',
  'Reopen': 'Wieder öffnen',
  'budget {0}': 'Abrechnung {0}',
  'Leave without saving?': 'Ohne Speichern verlassen?',
  'Stay': 'Bleiben',
  'Leave': 'Verlassen',
  'Budget · {0}': 'Abrechnung · {0}',
  'Download PDF': 'PDF herunterladen',
  'Changes not saved: they are lost if you reload the page.':
      'Änderungen nicht gespeichert: Sie gehen beim Neuladen der Seite verloren.',
  'No changes to save.': 'Keine Änderungen zu speichern.',
  'Save changes': 'Änderungen speichern',
  'Closed#budget': 'Abgeschlossen',
  'Closed on {0}': 'Abgeschlossen am {0}',
  'The totals are in the club balance: the families see them.':
      'Die Gesamtbeträge sind im Vereinssaldo: Die Familien sehen sie.',
  'Only admins see it. Close it when the costs are final.':
      'Nur für Admins sichtbar. Schließe sie ab, wenn die Kosten endgültig sind.',
  'Close budget': 'Abrechnung abschließen',
  'Empty fields use the default shown in grey: the registration, or the FISO entry fee (– = not entered in that race). Travel and accommodation (0–1): 1 = all with the club, 0 = not with the club, e.g. 0.5 for half the trip.':
      'Leere Felder verwenden den grau angezeigten Standardwert: die Anmeldung oder das FISO-Startgeld (– = bei diesem Wettkampf nicht gemeldet). Fahrt und Unterkunft (0–1): 1 = ganz mit dem Verein, 0 = nicht mit dem Verein, z. B. 0,5 für die halbe Reise.',
  'People are grouped and coloured by the place they leave from: the registration, or the postcode of their address. People not travelling with the club are at the end, without colour.':
      'Die Personen sind nach Abfahrtsort gruppiert und gefärbt: aus der Anmeldung oder der Postleitzahl der Adresse. Wer nicht mit dem Verein fährt, steht am Ende ohne Farbe.',
  'Cars: {0}': 'Autos: {0}',
  'Accommodation: {0}': 'Unterkunft: {0}',
  'Entry fees: {0}': 'Startgelder: {0}',
  'Add block': 'Block hinzufügen',
  'A block is another cost, e.g. a dinner: what the club and the people paid for it is shared by weight.':
      'Ein Block sind weitere Kosten, z. B. ein Abendessen: Was Verein und Personen dafür bezahlt haben, wird nach Gewicht aufgeteilt.',
  'Nobody registered yet.': 'Noch niemand angemeldet.',
  'Waiver from the club': 'Vereinszuschuss',
  'Given to each person with the right for the club waiver: juniors, unless changed in the profile. A new amount here replaces all the waivers typed in the table.':
      'Für jede Person mit Anspruch auf den Vereinszuschuss: Jugendliche, wenn im Profil nicht geändert. Ein neuer Betrag hier ersetzt alle in der Tabelle eingetragenen Zuschüsse.',
  '× {0} with the right': '× {0} mit Anspruch',
  'Cars': 'Autos',
  "Every person whose car drove athletes. The car's cost is paid back to its owner and shared among the people leaving from the same place by their travel share.":
      'Alle Personen, deren Auto Athleten gefahren hat. Die Kosten werden dem Besitzer erstattet und unter den Personen mit demselben Abfahrtsort nach ihrem Fahrtanteil aufgeteilt.',
  "Every person whose car drove athletes. The car's cost is paid back to its owner and shared among everyone by their travel share.":
      'Alle Personen, deren Auto Athleten gefahren hat. Die Kosten werden dem Besitzer erstattet und unter allen nach ihrem Fahrtanteil aufgeteilt.',
  'No car yet: tick "Car" in the table above.':
      'Noch kein Auto: Setze oben in der Tabelle den Haken bei „Auto“.',
  'Accommodation': 'Unterkunft',
  'Add accommodation': 'Unterkunft hinzufügen',
  'Shared among everyone by their accommodation share. If a person paid, the amount goes under "Owed: accom." in their row.':
      'Unter allen nach ihrem Unterkunftsanteil aufgeteilt. Hat eine Person bezahlt, steht der Betrag in ihrer Zeile unter „Erhält: Unterk.“.',
  '{0}: cars {1}': '{0}: Autos {1}',
  ' – nobody to share them: all travel shares are 0':
      ' – niemand zum Aufteilen: Alle Fahrtanteile sind 0',
  ' ÷ {0} travel shares = {1}': ' ÷ {0} Fahrtanteile = {1}',
  'Name': 'Name',
  'cancelled late': 'zu spät abgemeldet',
  'not registered': 'nicht angemeldet',
  'Class': 'Kategorie',
  'Due:\nentry fee': 'Zahlt:\nStartgeld',
  'Due: entry fee': 'Zahlt: Startgeld',
  'Owed:\nwaiver': 'Erhält:\nZuschuss',
  'Leaves\nfrom': 'Abfahrt\nab',
  'Travel\n0–1': 'Fahrt\n0–1',
  'Car': 'Auto',
  'Due:\ntravel': 'Zahlt:\nFahrt',
  'Owed:\ncar': 'Erhält:\nAuto',
  'Accom.\n0–1': 'Unterk.\n0–1',
  'Due:\naccom.': 'Zahlt:\nUnterk.',
  'Owed:\naccom.': 'Erhält:\nUnterk.',
  'Due:\nother': 'Zahlt:\nSonstiges',
  'Owed:\nother': 'Erhält:\nSonstiges',
  'Change {0}': '{0} ändern',
  'Rename': 'Umbenennen',
  'Owed:': 'Erhält:',
  'Weight\n0–1': 'Gewicht\n0–1',
  'Due:': 'Zahlt:',
  'Name, e.g. Dinner': 'Name, z. B. Abendessen',
  'Rename block': 'Block umbenennen',
  'Remove {0}?': '{0} entfernen?',
  'Its amounts and weights are removed.': 'Die Beträge und Gewichte werden entfernt.',
  'Club': 'Verein',
  'Paid:\nentry fees': 'Bezahlt:\nStartgelder',
  'Paid:\naccom.': 'Bezahlt:\nUnterk.',
  'Paid:': 'Bezahlt:',
  'Paid:\nother': 'Bezahlt:\nSonstiges',
  'Paid\nin total': 'Insgesamt\nbezahlt',
  'Back from\nthe people': 'Zurück von\nden Personen',
  'Waivers\ngiven': 'Gewährte\nZuschüsse',
  'Cost for\nthe club': 'Kosten für\nden Verein',
  'entry fees {0}': 'Startgelder {0}',
  'travel {0}': 'Fahrt {0}',
  'accommodation {0}': 'Unterkunft {0}',
  'other {0}': 'Sonstiges {0}',
  'Expenses: {0} = {1}': 'Ausgaben: {0} = {1}',
  'Paid in the end by: people {0} + club {1} = {2}':
      'Am Ende bezahlt von: Personen {0} + Verein {1} = {2}',
  '{0} is left to the club because nobody shares it: check the 0–1 columns.':
      '{0} bleiben beim Verein, weil niemand sie teilt: Prüfe die Spalten 0–1.',
  'Choose a person…': 'Person wählen…',
  'Who paid?': 'Wer hat bezahlt?',
  'Car of': 'Auto von',
  'Km': 'Km',
  '€ per km': '€ pro km',
  'Fuel €': 'Kraftstoff €',
  'Highway €': 'Maut €',
  'Other €': 'Sonstiges €',
  'Car total': 'Auto gesamt',
  'Total cost €': 'Gesamtkosten €',
  'Paid by': 'Bezahlt von',
  'e.g. Hotel Roma, 2 nights': 'z. B. Hotel Roma, 2 Nächte',
  'Owes the club': 'Schuldet dem Verein',
  'The club owes them': 'Der Verein schuldet den Betrag',

  // ---- lib/screens/club_picker_screen.dart
  'New club': 'Neuer Verein',
  'Club name': 'Name des Vereins',
  'Next': 'Weiter',
  'My clubs': 'Meine Vereine',
  'Sign out': 'Abmelden',
  'Your login is not connected to a club yet. Ask your club admin for your personal link and open it.':
      'Dein Konto ist noch mit keinem Verein verbunden. Bitte einen Admin deines Vereins um deinen persönlichen Link und öffne ihn.',
  'Admin': 'Admin',
  'Member': 'Mitglied',
  'Create a new club': 'Neuen Verein anlegen',

  // ---- lib/screens/family_detail_screen.dart
  'Rename family': 'Familie umbenennen',
  'Family name': 'Name der Familie',
  'Delete the family {0}?': 'Familie {0} löschen?',
  'The family is empty.': 'Die Familie ist leer.',
  '{0} was the last person in it.': '{0} war die letzte Person darin.',
  'Disconnect the login of {0}?': 'Konto von {0} trennen?',
  'That account loses access to this profile and to its children. The profile, registrations and balance stay. You can then send a new link.':
      'Das Konto verliert den Zugang zu diesem Profil und seinen Kindern. Profil, Anmeldungen und Saldo bleiben. Danach kannst du einen neuen Link senden.',
  'Disconnect': 'Trennen',
  'Login connected': 'Konto verbunden',
  'Link created, not used yet': 'Link erstellt, noch nicht benutzt',
  'No login': 'Kein Konto',
  "doesn't take part in activities": 'nimmt nicht an Aktivitäten teil',
  'sex or birth year missing': 'Geschlecht oder Geburtsjahr fehlt',
  'Move to another family': 'In eine andere Familie verschieben',
  'Disconnect login': 'Konto trennen',
  'Create a new login link': 'Neuen Zugangslink erstellen',
  'Create login link': 'Zugangslink erstellen',
  'Delete family': 'Familie löschen',
  'Parents can see and register every child in this family once their login is connected.':
      'Eltern können alle Kinder dieser Familie sehen und anmelden, sobald ihr Konto verbunden ist.',

  // ---- lib/screens/family_screen.dart
  'Thank you! The club will confirm your payment.':
      'Danke! Der Verein bestätigt deine Zahlung.',
  'SI card of {0}': 'SI-Card von {0}',
  'Your login is not connected to a profile yet. Ask your club admin for your personal link.':
      'Dein Konto ist noch mit keinem Profil verbunden. Bitte einen Admin deines Vereins um deinen persönlichen Link.',
  'Something else to correct? Ask your club admin.':
      'Ist noch etwas zu korrigieren? Wende dich an einen Admin deines Vereins.',
  'Family balance': 'Saldo der Familie',
  'To pay: {0}': 'Zu zahlen: {0}',
  'Credit: {0}': 'Guthaben: {0}',
  'All settled': 'Alles ausgeglichen',
  'Payments waiting for the club to confirm: {0}':
      'Zahlungen, die der Verein noch bestätigen muss: {0}',
  'You can pay now, or leave it on your balance for the next activities.':
      'Du kannst jetzt zahlen oder den Betrag für die nächsten Aktivitäten im Saldo lassen.',
  "I've paid": 'Ich habe bezahlt',
  'Enter the amounts as numbers, e.g. 25.50': 'Gib die Beträge als Zahlen ein, z. B. 25,50',
  'Enter how much you paid.': 'Gib ein, wie viel du bezahlt hast.',
  'How much did you pay for each person? The club checks and confirms it.':
      'Wie viel hast du für jede Person bezahlt? Der Verein prüft und bestätigt es.',
  'e.g. bank transfer on 12/03, Satispay': 'z. B. Überweisung am 12.03., Satispay',
  'Send': 'Senden',
  'Balance of {0}': 'Saldo von {0}',
  'Nothing yet.': 'Noch nichts.',
  ' · waiting for the club to confirm': ' · wartet auf Bestätigung des Vereins',
  ' · not accepted by the club': ' · vom Verein nicht akzeptiert',
  "Doesn't take part in activities": 'Nimmt nicht an Aktivitäten teil',
  'Born {0}': 'Jahrgang {0}',
  'Tel. {0}': 'Tel. {0}',
  'Medical certificate until {0}': 'Ärztliches Attest gültig bis {0}',
  'To pay {0}': 'Zu zahlen {0}',
  'Credit {0}': 'Guthaben {0}',
  'Settled': 'Ausgeglichen',
  ' · pending {0}': ' · wartet {0}',
  'Edit profile': 'Profil bearbeiten',
  'Change SI card': 'SI-Card ändern',
  'Give {0} a login': 'Zugang für {0} erstellen',

  // ---- lib/screens/fiso_import_screen.dart
  '{0} drafts created.': 'Erstellte Entwürfe: {0}',
  'Cancelled, already held or not confirmed by FISO':
      'Abgesagt, schon vorbei oder von der FISO nicht bestätigt',
  'Already imported': 'Schon importiert',
  'Already imported, but with the date {0}. Change it in the activity.':
      'Schon importiert, aber mit dem Datum {0}. Ändere es in der Aktivität.',
  'No level': 'Ohne Stufe',
  'Level {0}': 'Stufe {0}',
  'format not recognised: set it in the draft':
      'Format nicht erkannt: Lege es im Entwurf fest',
  '1. Open https://www.fiso.it/gare\n2. Filter: C-O, the year and the levels you want (e.g. 3° and 4° livello, or 1° and 2° for your region); tap Applica\n3. Tap "Scarica in formato csv"\n4. Choose the downloaded file here. For other levels or regions, download another file and import it too: races already imported are skipped.':
      '1. Öffne https://www.fiso.it/gare\n2. Filtere: C-O, das Jahr und die gewünschten Stufen (z. B. 3° und 4° livello, oder 1° und 2° für deine Region); tippe auf Applica\n3. Tippe auf „Scarica in formato csv“\n4. Wähle hier die heruntergeladene Datei. Für andere Stufen oder Regionen lade eine weitere Datei herunter und importiere sie auch: Schon importierte Wettkämpfe werden übersprungen.',
  'Choose file': 'Datei wählen',
  'The file has no C-O races.': 'Die Datei enthält keine C-O-Wettkämpfe.',
  'Create {0} drafts': 'Entwürfe erstellen ({0})',

  // ---- lib/screens/home_screen.dart
  'Notifications': 'Benachrichtigungen',
  'View as a member': 'Als Mitglied ansehen',
  'You see the app as a member. What you register or change is real.':
      'Du siehst die App als Mitglied. Was du anmeldest oder änderst, ist echt.',
  'Back to admin': 'Zurück zum Admin',
  'Activities': 'Aktivitäten',
  'Manage': 'Verwaltung',

  // ---- lib/screens/invite_screen.dart
  'Try again': 'Erneut versuchen',
  'This link has already been used or is no longer valid. If you have connected your login, just sign in. Otherwise ask your club admin for a new link.':
      'Dieser Link wurde schon benutzt oder ist nicht mehr gültig. Wenn dein Konto schon verbunden ist, melde dich einfach an. Sonst bitte einen Admin deines Vereins um einen neuen Link.',
  'Continue': 'Weiter',
  'Are you {0}?': 'Bist du {0}?',
  'This connects {0} to the profile of {1} in {2}.':
      'Damit wird {0} mit dem Profil von {1} in {2} verbunden.',
  'your login': 'dein Konto',
  'Yes, connect': 'Ja, verbinden',
  'Use a different account': 'Anderes Konto verwenden',
  'Not now': 'Nicht jetzt',

  // ---- lib/screens/manage_screen.dart
  'New family': 'Neue Familie',
  'Create': 'Anlegen',
  'Find a person': 'Person suchen',
  'Payment from {0}': 'Zahlung von {0}',
  'Amount received (€)': 'Erhaltener Betrag (€)',
  'Record': 'Erfassen',
  'Payment received': 'Zahlung erhalten',
  'Make {0} an admin?': '{0} zum Admin machen?',
  'Remove admin rights from {0}?': '{0} die Adminrechte entziehen?',
  'Confirm': 'Bestätigen',
  'Remove {0} from the club?': '{0} aus dem Verein entfernen?',
  'This login leaves the club and loses access to its profiles. The profiles and their registrations stay: you can send a new login link later.':
      'Dieses Konto verlässt den Verein und verliert den Zugang zu seinen Profilen. Die Profile und ihre Anmeldungen bleiben: Du kannst später einen neuen Zugangslink senden.',
  'Rename the club': 'Verein umbenennen',
  'Payments to approve ({0})': 'Zu bestätigende Zahlungen ({0})',
  'Record a payment': 'Zahlung erfassen',
  'Nothing to approve.': 'Nichts zu bestätigen.',
  'Reject': 'Ablehnen',
  'Approve': 'Bestätigen',
  'Families ({0})': 'Familien ({0})',
  'Create a family, add its parents and children, then send each person their login link.':
      'Lege eine Familie an, füge Eltern und Kinder hinzu und sende dann jeder Person ihren Zugangslink.',
  'Nobody added yet': 'Noch niemand hinzugefügt',
  'Connected logins ({0})': 'Verbundene Konten ({0})',
  'You': 'Du',
  'Remove admin rights': 'Adminrechte entziehen',
  'Make admin': 'Zum Admin machen',
  'Remove from the club': 'Aus dem Verein entfernen',
  'Reports': 'Berichte',
  'Balances': 'Saldi',
  "Everyone's balance, family by family": 'Der Saldo aller Personen, nach Familien',
  'Export the balances': 'Saldi exportieren',
  'Balance entries': 'Buchungen',
  'Every fee, payment and expense, for Excel':
      'Alle Gebühren, Zahlungen und Ausgaben, für Excel',
  'Export the balance entries': 'Buchungen exportieren',

  // ---- lib/screens/notifications_screen.dart
  'Permission was not given. Allow notifications for the browser in the phone settings, then try again.':
      'Die Erlaubnis wurde nicht erteilt. Erlaube dem Browser Benachrichtigungen in den Telefoneinstellungen und versuche es noch einmal.',
  'Notifications on this device': 'Benachrichtigungen auf diesem Gerät',
  'One moment… the first time this can take a minute':
      'Einen Moment… beim ersten Mal kann es eine Minute dauern',
  'Also when the app is closed': 'Auch wenn die App geschlossen ist',
  'Notifications are blocked': 'Benachrichtigungen sind blockiert',
  'Allow them for this site in the settings of the browser or phone, then open the app again.':
      'Erlaube sie für diese Seite in den Einstellungen des Browsers oder Telefons und öffne die App erneut.',
  'Get notifications on this iPhone or iPad':
      'Benachrichtigungen auf diesem iPhone oder iPad erhalten',
  'In Safari tap Share → Add to Home Screen, open MyOclub from there and come back to this page.':
      'Tippe in Safari auf Teilen → Zum Home-Bildschirm, öffne MyOclub von dort und komm auf diese Seite zurück.',
  'No notifications on this device': 'Keine Benachrichtigungen auf diesem Gerät',
  'You find the messages here when you open the app.':
      'Du findest die Nachrichten hier, wenn du die App öffnest.',
  'When registration opens, and the day before it closes':
      'Wenn die Anmeldung öffnet und am Tag vor Anmeldeschluss',
  'No messages yet.': 'Noch keine Nachrichten.',

  // ---- lib/screens/registration_form_screen.dart
  'Category *': 'Kategorie *',
  'e.g. {0}': 'z. B. {0}',
  'Sex or birth year is missing in the profile of {0}, so the age categories are not available. Ask your club admin to add it.':
      'Im Profil von {0} fehlt das Geschlecht oder das Geburtsjahr, daher sind die Alterskategorien nicht verfügbar. Bitte einen Admin deines Vereins, es zu ergänzen.',
  'This activity has no category for {0}.': 'Diese Aktivität hat keine Kategorie für {0}.',
  '{0} (age category)': '{0} (Alterskategorie)',
  'Choose a category first.': 'Wähle zuerst eine Kategorie.',
  'Please answer: {0}': 'Bitte beantworten: {0}',
  'Taking part?': 'Teilnahme?',
  "Visible to everyone under \"Who's coming\"": 'Für alle sichtbar unter „Wer kommt“',
  'Note for the {0} Direttivo only': 'Bemerkung nur für den Vorstand von {0}',
  'Only the club admins can read it': 'Nur die Admins des Vereins können sie lesen',

  // ---- lib/screens/reset_password_screen.dart
  'If this email has an account, a code is on its way.':
      'Falls es zu dieser E-Mail ein Konto gibt, ist ein Code unterwegs.',
  'Password changed.': 'Passwort geändert.',
  'Reset password': 'Passwort zurücksetzen',
  'Enter the code from the email and choose a new password. Check the spam folder too.':
      'Gib den Code aus der E-Mail ein und wähle ein neues Passwort. Sieh auch im Spam-Ordner nach.',
  'We send a code to your login email.': 'Wir senden einen Code an deine Login-E-Mail.',
  'Enter a valid email': 'Gib eine gültige E-Mail ein',
  'Code from the email': 'Code aus der E-Mail',
  'Enter the code': 'Gib den Code ein',
  'New password': 'Neues Passwort',
  'At least 8 characters': 'Mindestens 8 Zeichen',
  'Save new password': 'Neues Passwort speichern',
  'Send code': 'Code senden',
  'Send a new code': 'Neuen Code senden',
  'I already have a code': 'Ich habe schon einen Code',

  // ---- lib/screens/sign_in_screen.dart
  'Account created. Check your email to confirm it, then sign in here to finish.':
      'Konto erstellt. Bestätige es über die E-Mail, die du erhalten hast, und melde dich dann hier an.',
  "You're invited to {0} as {1}": 'Du bist bei {0} als {1} eingeladen',
  'Password': 'Passwort',
  'Create account': 'Konto erstellen',
  'Sign in': 'Anmelden',
  'I already have an account': 'Ich habe schon ein Konto',
  'New here? Create an account': 'Neu hier? Konto erstellen',
  'Forgot password?': 'Passwort vergessen?',

  // ---- lib/screens/trip_detail_screen.dart
  'Registration has closed. The costs the club has already paid will be charged.':
      'Die Anmeldung ist geschlossen. Die Kosten, die der Verein schon bezahlt hat, werden berechnet.',
  'All races of the trip are cancelled too.':
      'Alle Wettkämpfe der Reise werden ebenfalls abgemeldet.',
  'Export the people on the trip': 'Personen der Reise exportieren',
  'Edit trip': 'Reise bearbeiten',
  'Races': 'Wettkämpfe',
  'No races yet.': 'Noch keine Wettkämpfe.',
  '{0} running': 'Am Start: {0}',
  'Trip · {0}': 'Reise · {0}',
  'Registration opens {0}': 'Anmeldung ab {0}',
  "Doesn't run": 'Läuft nicht',
  "{0} don't run": 'Laufen nicht: {0}',
  'Nobody': 'Niemand',

  // ---- lib/screens/trip_editor_screen.dart
  'Delete trip?': 'Reise löschen?',
  'The registrations for the trip are deleted. The races stay, as single competitions, with their registrations.':
      'Die Anmeldungen zur Reise werden gelöscht. Die Wettkämpfe bleiben als einzelne Wettkämpfe mit ihren Anmeldungen erhalten.',
  'Back to the default': 'Zurück zum Standard',
  'New trip': 'Neue Reise',
  'Delete trip': 'Reise löschen',
  'A trip groups the races of one journey. People register once, answer the questions below and choose the races they run.':
      'Eine Reise fasst die Wettkämpfe einer Fahrt zusammen. Man meldet sich einmal an, beantwortet die Fragen unten und wählt die Wettkämpfe.',
  'e.g. Coppa Italia 1+2 – Abruzzo': 'z. B. Coppa Italia 1+2 – Abruzzo',
  'Travel, accommodation, programme…': 'Fahrt, Unterkunft, Programm…',
  'Also the status of its races': 'Gilt auch für ihre Wettkämpfe',
  'As soon as the trip is published': 'Sobald die Reise veröffentlicht ist',
  'Automatic: 9 days before the first race': 'Automatisch: 9 Tage vor dem ersten Wettkampf',
  'Automatic: {0} (from the first race)': 'Automatisch: {0} (nach dem ersten Wettkampf)',
  'Add existing': 'Vorhandene hinzufügen',
  'New race': 'Neuer Wettkampf',
  'No races yet. Add imported FISO races, or create a new one.':
      'Noch keine Wettkämpfe. Füge importierte FISO-Wettkämpfe hinzu oder lege einen neuen an.',
  'Take out of the trip': 'Aus der Reise entfernen',
  'Add races': 'Wettkämpfe hinzufügen',
  'No upcoming competition outside a trip.':
      'Keine anstehenden Wettkämpfe außerhalb einer Reise.',
  'Add': 'Hinzufügen',

  // ---- lib/screens/trip_registration_screen.dart
  'Choose a category for {0}.': 'Wähle eine Kategorie für {0}.',
  'Sex or birth year is missing in the profile of {0}: ask your club admin to add it.':
      'Im Profil von {0} fehlt das Geschlecht oder das Geburtsjahr: Bitte einen Admin deines Vereins, es zu ergänzen.',
  'This race has no category for {0}.': 'Dieser Wettkampf hat keine Kategorie für {0}.',

  // ---- lib/ui/budget_pdf.dart
  ' (cancelled late)': ' (zu spät abgemeldet)',
  ' (not registered)': ' (nicht angemeldet)',
  'Total > 0: owes the club. Total < 0: the club owes them.':
      'Gesamt > 0: schuldet dem Verein. Gesamt < 0: der Verein schuldet der Person.',
  'Waiver from the club: € {0}.': 'Vereinszuschuss: € {0}.',
  'Other: see the next table.': 'Sonstiges: siehe nächste Tabelle.',
  'Class {0}': 'Kategorie {0}',
  'Due: entry fee {0}': 'Zahlt: Startgeld {0}',
  'Owed: waiver': 'Erhält: Zuschuss',
  'Travel 0–1': 'Fahrt 0–1',
  'Due: travel': 'Zahlt: Fahrt',
  'Owed: car': 'Erhält: Auto',
  'Accom. 0–1': 'Unterk. 0–1',
  'Due: accom.': 'Zahlt: Unterk.',
  'Owed: accom.': 'Erhält: Unterk.',
  'Due: other': 'Zahlt: Sonstiges',
  'Owed: other': 'Erhält: Sonstiges',
  'Other costs': 'Sonstige Kosten',
  'Other costs (continued)': 'Sonstige Kosten (Fortsetzung)',
  'Owed: {0}': 'Erhält: {0}',
  'Weight 0–1': 'Gewicht 0–1',
  'Due: {0}': 'Zahlt: {0}',
  'Expenses {0} = people {1} + club {2}': 'Ausgaben {0} = Personen {1} + Verein {2}',
  'Paid: entry fees': 'Bezahlt: Startgelder',
  'Paid: accom.': 'Bezahlt: Unterk.',
  'Paid: {0}': 'Bezahlt: {0}',
  'Paid: other': 'Bezahlt: Sonstiges',
  'Paid in total': 'Insgesamt bezahlt',
  'Back from the people': 'Zurück von den Personen',
  'Waivers given': 'Gewährte Zuschüsse',
  'Cost for the club': 'Kosten für den Verein',
  'Fuel': 'Kraftstoff',
  'Highway': 'Maut',
  'Total cost': 'Gesamtkosten',
  '{0} – Budget: {1}': '{0} – Abrechnung: {1}',
  '{0} · made on {1} · amounts in €': '{0} · erstellt am {1} · Beträge in €',

  // ---- lib/ui/budget_result.dart
  "It is in your balance (Family tab): pay it there with \"I've paid\", or leave it for the next activities.":
      'Es steht in deinem Saldo (Tab Familie): Zahle dort mit „Ich habe bezahlt“ oder lass es für die nächsten Aktivitäten stehen.',

  // ---- lib/ui/family_picker.dart
  'Move {0} to': '{0} verschieben nach',
  'Family, or the name of someone in it': 'Familie oder Name einer Person darin',
  'A new family': 'Eine neue Familie',
  'No family found.': 'Keine Familie gefunden.',
  'Nobody yet': 'Noch niemand',

  // ---- lib/ui/helpers.dart
  'Login link for {0}': 'Zugangslink für {0}',
  'Send this link only to {0}. It works once and is valid for 14 days. Any earlier link no longer works.':
      'Sende diesen Link nur an {0}. Er funktioniert einmal und ist 14 Tage gültig. Frühere Links funktionieren nicht mehr.',
  'Copy link': 'Link kopieren',
  'Link copied.': 'Link kopiert.',
  'Delete': 'Löschen',

  // ---- lib/ui/person_picker.dart
  'Register someone': 'Person anmelden',
  'Name or surname': 'Vor- oder Nachname',
  'Nobody found. People from outside the club are added first under Manage.':
      'Niemand gefunden. Personen von außerhalb des Vereins werden zuerst unter Verwaltung hinzugefügt.',

  // ---- lib/ui/report_export.dart
  'Export': 'Exportieren',
  'Download CSV (Excel)': 'CSV herunterladen (Excel)',

  // ---- lib/ui/travel_questions.dart
  'Say how many places there are in your car.': 'Gib an, wie viele Plätze dein Auto hat.',
  'Travelling with the club?': 'Fahrt mit dem Verein?',
  'Where do you leave from?': 'Wo fährst du ab?',
  'Proposed from the address in the profile': 'Vorschlag nach der Adresse im Profil',
  'Can you put your car?': 'Kannst du dein Auto stellen?',
  'How many places on your car (including you)? *':
      'Wie viele Plätze in deinem Auto (mit dir)? *',
  'Accommodation with the club?': 'Unterkunft mit dem Verein?',
  'Add questions about travel?': 'Fragen zur Fahrt hinzufügen?',
  'Travelling with the club and where from (not in trainings and events); for parents also their car and its places':
      'Fahrt mit dem Verein und Abfahrtsort (nicht bei Trainings und Veranstaltungen); für Eltern auch ihr Auto und seine Plätze',
  'Add questions about accommodation?': 'Fragen zur Unterkunft hinzufügen?',

  // ---- lib/screens – language of the club
  'Language': 'Sprache',
  'Language of the club': 'Sprache des Vereins',
  'Everyone in the club sees the app and gets its messages in this language':
      'Alle im Verein sehen die App und erhalten ihre Nachrichten in dieser Sprache',

  // ---- lib/ui/push.dart
  'The notification service does not answer. Try again later.':
      'Der Benachrichtigungsdienst antwortet nicht. Versuche es später noch einmal.',

  // ---- Error messages of the database (supabase/migrations) and of the login
  'Activity not found': 'Aktivität nicht gefunden',
  'Athlete belongs to another club': 'Die Person gehört zu einem anderen Verein',
  'Choose a category': 'Wähle eine Kategorie',
  'Event not found': 'Veranstaltung nicht gefunden',
  'Invalid or expired code': 'Code ungültig oder abgelaufen',
  'Only club admins can close a budget':
      'Nur Admins des Vereins können eine Abrechnung abschließen',
  'Only club admins can create invites':
      'Nur Admins des Vereins können Einladungen erstellen',
  'Only club admins can delete a person': 'Nur Admins des Vereins können eine Person löschen',
  'Only club admins can delete the club': 'Nur Admins des Vereins können den Verein löschen',
  'Only club admins can disconnect a login':
      'Nur Admins des Vereins können ein Konto trennen',
  'Only club admins can remove a login': 'Nur Admins des Vereins können ein Konto entfernen',
  'Only club admins can reopen a budget':
      'Nur Admins des Vereins können eine Abrechnung wieder öffnen',
  'Only the platform owner can create clubs':
      'Nur der Betreiber der Plattform kann Vereine anlegen',
  'Please sign in first': 'Melde dich zuerst an',
  'Registration has not opened yet': 'Die Anmeldung ist noch nicht offen',
  'Registration is closed': 'Die Anmeldung ist geschlossen',
  'Registration is not open for this activity':
      'Die Anmeldung für diese Aktivität ist nicht offen',
  'Registration is not open for this event':
      'Die Anmeldung für diese Veranstaltung ist nicht offen',
  'Registration is not open for this trip': 'Die Anmeldung für diese Reise ist nicht offen',
  'Registration not found': 'Anmeldung nicht gefunden',
  'relation must be self or guardian': 'Die Beziehung muss self oder guardian sein',
  'Say whether you stay in the club accommodation':
      'Gib an, ob du in der Vereinsunterkunft übernachtest',
  'Say whether you travel and stay with the club':
      'Gib an, ob du mit dem Verein fährst und übernachtest',
  'Say whether you travel with the club': 'Gib an, ob du mit dem Verein fährst',
  'Sign in first': 'Melde dich zuerst an',
  'The activity is already completed': 'Die Aktivität ist schon abgeschlossen',
  'The event is already over': 'Die Veranstaltung ist schon vorbei',
  'The name does not match': 'Der Name stimmt nicht überein',
  'The trip belongs to another club': 'Die Reise gehört zu einem anderen Verein',
  'The trip is already completed': 'Die Reise ist schon abgeschlossen',
  'This activity is full': 'Diese Aktivität ist ausgebucht',
  'This athlete cannot run in category {0} in this race':
      'Diese Person kann bei diesem Wettkampf nicht in der Kategorie {0} laufen',
  'This browser is not supported for notifications':
      'Dieser Browser unterstützt keine Benachrichtigungen',
  'This budget is already closed': 'Diese Abrechnung ist schon abgeschlossen',
  'This budget is not closed': 'Diese Abrechnung ist nicht abgeschlossen',
  'This link is no longer valid. Ask for a new one.':
      'Dieser Link ist nicht mehr gültig. Bitte um einen neuen.',
  'This person already has a login': 'Diese Person hat schon ein Konto',
  'This person belongs to another club': 'Diese Person gehört zu einem anderen Verein',
  'This person has entries in the club balance and cannot be deleted':
      'Diese Person hat Buchungen im Vereinssaldo und kann nicht gelöscht werden',
  'This profile already has a login': 'Dieses Profil hat schon ein Konto',
  'This race is not part of the trip': 'Dieser Wettkampf gehört nicht zur Reise',
  'This race is part of a trip: change the trip registration':
      'Dieser Wettkampf gehört zu einer Reise: Ändere die Anmeldung zur Reise',
  'This race is part of a trip: register for the trip':
      'Dieser Wettkampf gehört zu einer Reise: Melde dich für die Reise an',
  'This registration is not active': 'Diese Anmeldung ist nicht aktiv',
  'Trip not found': 'Reise nicht gefunden',
  'You already have your own athlete profile in this club':
      'Du hast in diesem Verein schon ein eigenes Profil',
  'You are not a member of this club': 'Du bist kein Mitglied dieses Vereins',
  'You cannot answer for this person': 'Du kannst nicht für diese Person antworten',
  'You cannot cancel this registration': 'Du kannst diese Anmeldung nicht stornieren',
  'You cannot change this SI card': 'Du kannst diese SI-Card nicht ändern',
  'You cannot create a link for this person':
      'Du kannst für diese Person keinen Link erstellen',
  'You cannot manage this athlete': 'Du kannst diese Person nicht verwalten',
  'You cannot register this athlete': 'Du kannst diese Person nicht anmelden',
  'You cannot register this person': 'Du kannst diese Person nicht anmelden',
  'You cannot remove yourself': 'Du kannst dich nicht selbst entfernen',
  'You cannot see this athlete': 'Du kannst diese Person nicht sehen',
  'Your account is already connected to another profile in this club. Sign out and use a different account for this link.':
      'Dein Konto ist schon mit einem anderen Profil in diesem Verein verbunden. Melde dich ab und verwende für diesen Link ein anderes Konto.',
  'Invalid login credentials': 'E-Mail oder Passwort falsch',
  'Email not confirmed': 'E-Mail noch nicht bestätigt: Öffne den Link, den du erhalten hast',
  'User already registered': 'Zu dieser E-Mail gibt es schon ein Konto',
  'Token has expired or is invalid': 'Der Code ist abgelaufen oder ungültig',
  'New password should be different from the old password.':
      'Das neue Passwort muss sich vom alten unterscheiden.',
  'For security purposes, you can only request this after {0} seconds.':
      'Aus Sicherheitsgründen kannst du das erst in {0} Sekunden wieder anfordern.',
  'email rate limit exceeded': 'Zu viele E-Mails gesendet. Versuche es später noch einmal.',
};
