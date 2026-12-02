// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Gujarati (`gu`).
class L10nGu extends L10n {
  L10nGu([String locale = 'gu']) : super(locale);

  @override
  String get appName => 'My Train';

  @override
  String get navTrack => 'ટ્રૅક';

  @override
  String get navPnr => 'PNR';

  @override
  String get navBook => 'બુકિંગ';

  @override
  String get navProfile => 'પ્રોફાઇલ';

  @override
  String get navGames => 'Games';

  @override
  String get gamesTitle => 'Offline Games';

  @override
  String get gamesSubtitle =>
      'No signal needed — play anywhere on your journey';

  @override
  String get gamesSectionPlay => 'PLAY';

  @override
  String get gamesSectionRecords => 'YOUR RECORDS';

  @override
  String get game2048Name => '2048';

  @override
  String get game2048Tagline => 'Swipe to merge tiles';

  @override
  String get ticTacToeName => 'Tic-Tac-Toe';

  @override
  String get ticTacToeTagline => 'Beat the unbeatable AI';

  @override
  String get ludoName => 'Ludo';

  @override
  String get ludoTagline => 'Race four pieces home';

  @override
  String get ludoStart => 'Start Game';

  @override
  String get ludoSetupTitle => 'Ludo';

  @override
  String get ludoSetupBody =>
      'You play red and roll first. Get all four pieces home before the bot does.';

  @override
  String get ludoOpponents => 'OPPONENTS';

  @override
  String get ludoOneBot => '1 bot';

  @override
  String get ludoDifficulty => 'DIFFICULTY';

  @override
  String get ludoCasual => 'Casual';

  @override
  String get ludoSharp => 'Sharp';

  @override
  String get ludoYourTurn => 'Your turn — roll';

  @override
  String get ludoTapPiece => 'Tap a piece to move it';

  @override
  String get ludoRolling => 'Rolling…';

  @override
  String get ludoMoving => 'Moving…';

  @override
  String ludoBotTurn(String seat) {
    return '$seat is thinking…';
  }

  @override
  String get ludoNoMove => 'No legal move — turn passes';

  @override
  String get ludoThreeSixes => 'Three sixes — turn forfeited';

  @override
  String get ludoCaptured => 'Captured!';

  @override
  String get ludoYouWin => 'You win!';

  @override
  String ludoYouLose(String seat) {
    return '$seat got home first';
  }

  @override
  String get ludoRecordWins => 'WINS';

  @override
  String get ludoRecordPlayed => 'PLAYED';

  @override
  String get ludoSeatRed => 'Red';

  @override
  String get ludoSeatGreen => 'Green';

  @override
  String get ludoSeatYellow => 'Yellow';

  @override
  String get ludoSeatBlue => 'Blue';

  @override
  String ludoHomeCount(int count) {
    return '$count home';
  }

  @override
  String get gamesBestScore => 'BEST';

  @override
  String get gamesScore => 'SCORE';

  @override
  String get gamesHighestTile => 'BEST TILE';

  @override
  String get gamesNewGame => 'New Game';

  @override
  String get gamesTryAgain => 'Try Again';

  @override
  String get gamesPlayAgain => 'Play Again';

  @override
  String get gamesUndo => 'Undo';

  @override
  String get games2048Won => 'You reached 2048!';

  @override
  String get games2048KeepGoing => 'Keep Going';

  @override
  String get games2048GameOver => 'No moves left';

  @override
  String get games2048Hint => 'Swipe to move all tiles. Same numbers merge.';

  @override
  String get ticTacToeVsAi => 'vs AI';

  @override
  String get ticTacToeTwoPlayer => '2 Players';

  @override
  String get ticTacToeYourTurn => 'Your turn';

  @override
  String get ticTacToeAiTurn => 'AI thinking…';

  @override
  String ticTacToePlayerTurn(String mark) {
    return '$mark to play';
  }

  @override
  String get ticTacToeYouWin => 'You win!';

  @override
  String get ticTacToeYouLose => 'AI wins';

  @override
  String get ticTacToeDraw => 'Draw';

  @override
  String ticTacToeMarkWins(String mark) {
    return '$mark wins!';
  }

  @override
  String get ticTacToeRecordWins => 'Won';

  @override
  String get ticTacToeRecordLosses => 'Lost';

  @override
  String get ticTacToeRecordDraws => 'Drawn';

  @override
  String get ticTacToeAiNote => 'Only games against the AI are counted.';

  @override
  String get gamesResetRecords => 'Reset records';

  @override
  String get gamesResetConfirmTitle => 'Reset game records?';

  @override
  String get gamesResetConfirmBody =>
      'Your best score and win record will be cleared. This cannot be undone.';

  @override
  String get gamesResetConfirmAction => 'Reset';

  @override
  String get gamesCancel => 'Cancel';

  @override
  String get gamesNoRecordsYet => 'No games played yet';

  @override
  String get heroTitle => 'તમારી આગામી સફર ટ્રૅક કરો';

  @override
  String get heroSubtitle =>
      'સમગ્ર ભારતમાં લાઇવ સ્થિતિ, PNR અને પ્લેટફોર્મ માહિતી';

  @override
  String get nearestStation => 'નજીકનું સ્ટેશન';

  @override
  String get usingNearestStation => 'નજીકનું સ્ટેશન વપરાઈ રહ્યું છે';

  @override
  String get searchByRoute => 'માર્ગ પ્રમાણે';

  @override
  String get searchByTrainNo => 'ટ્રેન નંબર પ્રમાણે';

  @override
  String get searchByMetro => 'Metro';

  @override
  String get fieldFrom => 'ક્યાંથી';

  @override
  String get fieldTo => 'ક્યાં સુધી';

  @override
  String get selectStation => 'સ્ટેશન પસંદ કરો';

  @override
  String get searchTrains => 'ટ્રેનો શોધો';

  @override
  String get hintTrainNumber => 'ટ્રેન નંબર દાખલ કરો (દા.ત. 12951)';

  @override
  String get hintSearchAny => 'ટ્રેનનું નામ, નંબર અથવા સ્ટેશન શોધો';

  @override
  String get searchCityStationCode => 'શહેર, સ્ટેશન અથવા કોડ શોધો';

  @override
  String get selectOrigin => 'પ્રસ્થાન સ્ટેશન પસંદ કરો';

  @override
  String get selectDestination => 'ગંતવ્ય સ્ટેશન પસંદ કરો';

  @override
  String get sectionRecent => 'તાજેતરના';

  @override
  String get sectionPopular => 'લોકપ્રિય સ્ટેશનો';

  @override
  String get filterAllTrains => 'બધી ટ્રેનો';

  @override
  String get filterNearby => 'નજીકમાં';

  @override
  String get filterRunningStatus => 'ચાલવાની સ્થિતિ';

  @override
  String get filterPnrStatus => 'PNR સ્થિતિ';

  @override
  String get filterLiveMap => 'લાઇવ નકશો';

  @override
  String get filterExpress => 'એક્સપ્રેસ';

  @override
  String get filterSuperfast => 'સુપરફાસ્ટ';

  @override
  String get filterPassenger => 'પેસેન્જર';

  @override
  String get filterOnTime => 'સમયસર';

  @override
  String get filterDelayed => 'વિલંબ';

  @override
  String countDepartures(int count) {
    return '$count આગામી પ્રસ્થાનો';
  }

  @override
  String countNearYou(int count) {
    return 'તમારી નજીક $count ટ્રેનો';
  }

  @override
  String countRunning(int count) {
    return '$count ટ્રેનો ચાલી રહી છે';
  }

  @override
  String countOnRoute(int count, Object from, Object to) {
    return '$count ટ્રેનો · $from → $to';
  }

  @override
  String countMatching(int count, Object query) {
    return '\"$query\" સાથે મેળ ખાતી $count';
  }

  @override
  String get sectionPersonal => 'PERSONAL';

  @override
  String get sectionSpot => 'SPOT SETTINGS';

  @override
  String get sectionSpeedometer => 'SPEEDOMETER SETTINGS';

  @override
  String get sectionMapView => 'MAP VIEW';

  @override
  String get sectionThreeDView => '3D LIVE VIEW';

  @override
  String get sectionSearchResults => 'SEARCH RESULTS';

  @override
  String get sectionAlarm => 'ALARM SETTINGS';

  @override
  String get timeSettings => 'Time settings';

  @override
  String get timeSettingsHint => 'Show times as AM/PM instead of 24-hour';

  @override
  String get insideTrainSetting => 'Are you inside train option';

  @override
  String get insideTrainSettingHint =>
      'Suggest sharing your location when a journey opens';

  @override
  String get spotNotifications => 'Spot notifications';

  @override
  String get spotNotificationsHint =>
      'Your location as a standing notification';

  @override
  String get spotNotificationsUnsupported =>
      'Not available in this build — needs a notification plugin, and has no web equivalent';

  @override
  String get speedometerSetting => 'Speedometer (Beta)';

  @override
  String get speedometerSettingHint => 'Show live GPS speed while tracking';

  @override
  String get speedometerRequiresGps =>
      'Appears on the tracking screen once you start sharing your location in GPS mode, which is where the speed reading comes from.';

  @override
  String get mapViewSetting => 'Route map on train cards';

  @override
  String get mapViewSettingHint =>
      'Show a satellite map of the route in search results';

  @override
  String get mapViewOffNote =>
      'Off by default to save mobile data — each map on screen downloads satellite tiles. Turn it on any time.';

  @override
  String get mapViewOnNote =>
      'Every train card in your search results now loads a satellite map of its route.';

  @override
  String get threeDViewSetting => '3D train & station view';

  @override
  String get threeDViewSettingHint =>
      'Watch an interactive 3D train and station diorama while tracking';

  @override
  String get threeDViewOffNote =>
      'Off by default to keep the app small — 3D train & station models are downloaded only if you enable this.';

  @override
  String get threeDDownloadPack => 'Download 3D pack';

  @override
  String get threeDClearCache => 'Delete 3D pack';

  @override
  String get compactResultsSetting => 'Compact search results';

  @override
  String get compactResultsSettingHint =>
      'Fit more trains on screen by tightening each card';

  @override
  String get compactResultsOffNote =>
      'Results use the roomy layout. Trains that have already left are dimmed either way — that is not affected by this switch.';

  @override
  String get compactResultsOnNote =>
      'Cards are tighter and the weekday row uses single letters. Same information, more trains per screen.';

  @override
  String get notRunningToday => 'Not running today';

  @override
  String get alarmTone => 'Alarm tone';

  @override
  String alarmToneChanged(String tone) {
    return 'Alarm tone set to $tone';
  }

  @override
  String get alarmTonePlaybackNote =>
      'Select an alarm tone to preview and set your preferred sound.';

  @override
  String get noTrainsMatch => 'તમારા ફિલ્ટર સાથે કોઈ ટ્રેન મેળ ખાતી નથી';

  @override
  String trainNotFound(String number) {
    return 'Train $number not found';
  }

  @override
  String get trainNotFoundHint => 'Check the number and try again';

  @override
  String get trainLookupFailed => 'Couldn\'t check right now';

  @override
  String get trainLookupFailedHint =>
      'Something went wrong reaching the railway data. Try again in a moment.';

  @override
  String searchingTrain(String number) {
    return 'Looking up train $number…';
  }

  @override
  String get statusOnTime => 'સમયસર';

  @override
  String statusDelayedMin(int minutes) {
    return '$minutes મિનિટ વિલંબ';
  }

  @override
  String platformAndEta(Object platform, int minutes) {
    return 'PF $platform · $minutes મિનિટમાં';
  }

  @override
  String get platformTba => 'પ્લેટફોર્મ જાહેર નથી';

  @override
  String get liveGps => 'લાઇવ GPS';

  @override
  String get pantry => 'પેન્ટ્રી';

  @override
  String get acThreeTier => 'AC 3-ટાયર';

  @override
  String get acTwoTier => 'AC 2-ટાયર';

  @override
  String scheduledDays(Object days) {
    return 'નિર્ધારિત · $days';
  }

  @override
  String get runsDaily => 'દરરોજ';

  @override
  String get bookTitle => 'તમારી ટિકિટ બુક કરો';

  @override
  String get bookBody => 'આરક્ષણ સત્તાવાર IRCTC પોર્ટલ પર થાય છે.';

  @override
  String get bookCta => 'IRCTC પર આગળ વધો';

  @override
  String get bookSheetTitle => 'IRCTC પર બુક કરો';

  @override
  String get bookSheetBody => 'ટિકિટ બુકિંગ સત્તાવાર IRCTC પોર્ટલ પર થાય છે.';

  @override
  String get bookOpening => 'IRCTC ખૂલી રહ્યું છે — સંકલન ટૂંક સમયમાં';

  @override
  String get cancel => 'રદ કરો';

  @override
  String get tryAgain => 'ફરી પ્રયાસ કરો';

  @override
  String get gotIt => 'સમજ્યું';

  @override
  String get pnrHint => '10 અંકનો PNR';

  @override
  String get pnrCheckCta => 'PNR સ્થિતિ તપાસો';

  @override
  String get pnrNotFoundTitle => 'PNR મળ્યો નથી';

  @override
  String pnrNotFoundBody(Object pnr) {
    return 'PNR $pnr મળ્યો નથી. તમારી ટિકિટ પરનો 10 અંકનો નંબર તપાસો અને ફરી પ્રયાસ કરો.';
  }

  @override
  String get pnrSampleTip =>
      'સૂચન: લાઇવ ઉદાહરણ જોવા માટે ઉપરના નમૂના પર ટૅપ કરો.';

  @override
  String get pnrSampleConfirmed => 'કન્ફર્મ';

  @override
  String get pnrSampleWaitlisted => 'વેઇટિંગ લિસ્ટ';

  @override
  String get pnrSampleMixed => 'મિશ્ર';

  @override
  String get checkBackLaterTitle => 'પછી તપાસો';

  @override
  String get pnrQuotaBody =>
      'માસિક વિનંતી મર્યાદા પૂરી થવાથી લાઇવ PNR માહિતી હાલ ઉપલબ્ધ નથી. કૃપા કરીને પછી પ્રયાસ કરો.';

  @override
  String get routeUnavailableTitle => 'માર્ગ ઉપલબ્ધ નથી';

  @override
  String routeUnavailableGeneric(Object number) {
    return 'ટ્રેન $number નો માર્ગ લોડ થઈ શક્યો નથી.';
  }

  @override
  String get routeUnavailableNotConnected =>
      'આ બિલ્ડમાં લાઇવ માર્ગ ડેટા હજી જોડાયેલ નથી.';

  @override
  String get routeUnavailableQuota =>
      'લાઇવ રેલવે ડેટા હાલ ઉપલબ્ધ નથી. કૃપા કરીને પછી તપાસો.';

  @override
  String routeUnavailableInconsistent(Object number) {
    return 'ટ્રેન $number નો માર્ગ ડેટા અસંગત લાગે છે, તેથી બતાવવામાં આવતો નથી.';
  }

  @override
  String liveTimelineStations(int count) {
    return 'લાઇવ ટાઇમલાઇન · $count સ્ટેશનો';
  }

  @override
  String get destinationAlarm => 'ગંતવ્ય એલાર્મ';

  @override
  String get coachPosition => 'કોચ સ્થાન';

  @override
  String get setAlarm => 'એલાર્મ સેટ કરો';

  @override
  String get unableToFetchRoute => 'માર્ગ મેળવી શકાયો નથી. કનેક્શન તપાસો.';

  @override
  String get settingsTitle => 'સેટિંગ્સ';

  @override
  String get sectionAppearance => 'દેખાવ';

  @override
  String get themeSystem => 'સિસ્ટમ';

  @override
  String get themeLight => 'લાઇટ';

  @override
  String get themeDark => 'ડાર્ક';

  @override
  String get appearanceHint =>
      'My Train કેવું દેખાય તે પસંદ કરો. \"સિસ્ટમ\" તમારા ઉપકરણની સેટિંગ અનુસરે છે.';

  @override
  String get sectionLanguage => 'ભાષા';

  @override
  String get language => 'ભાષા';

  @override
  String get sectionAbout => 'એપ્લિકેશન વિશે';

  @override
  String aboutVersion(Object version) {
    return 'આવૃત્તિ $version';
  }

  @override
  String get aboutCoverage => 'કવરેજ';

  @override
  String aboutCoverageValue(Object count) {
    return '$count રેલવે સ્ટેશનો';
  }

  @override
  String get aboutStationData => 'સ્ટેશન ડેટા';

  @override
  String get chooseLanguage => 'ભાષા પસંદ કરો';

  @override
  String get chooseLanguageSubtitle =>
      'My Train કઈ ભાષામાં વાંચવું છે તે પસંદ કરો.';

  @override
  String get submit => 'સબમિટ કરો';

  @override
  String languageChanged(Object language) {
    return 'ભાષા $language પર સેટ કરી';
  }

  @override
  String platformNumber(Object platform) {
    return 'પ્લેટફોર્મ $platform';
  }

  @override
  String get weekdayLetters => 'રવિ,સોમ,મંગળ,બુધ,ગુરુ,શુક્ર,શનિ';

  @override
  String get weekdayLettersCompact => 'S,M,T,W,T,F,S';

  @override
  String runsUntil(Object date) {
    return '$date સુધી ચાલે છે';
  }
}
