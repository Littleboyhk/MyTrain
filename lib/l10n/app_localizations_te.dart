// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Telugu (`te`).
class L10nTe extends L10n {
  L10nTe([String locale = 'te']) : super(locale);

  @override
  String get appName => 'My Train';

  @override
  String get navTrack => 'ట్రాక్';

  @override
  String get navPnr => 'PNR';

  @override
  String get navBook => 'బుకింగ్';

  @override
  String get navProfile => 'ప్రొఫైల్';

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
  String get heroTitle => 'మీ తదుపరి ప్రయాణాన్ని ట్రాక్ చేయండి';

  @override
  String get heroSubtitle =>
      'భారతదేశం అంతటా లైవ్ స్టేటస్, PNR మరియు ప్లాట్‌ఫారమ్ సమాచారం';

  @override
  String get nearestStation => 'సమీప స్టేషన్';

  @override
  String get usingNearestStation => 'సమీప స్టేషన్ ఉపయోగించబడుతోంది';

  @override
  String get searchByRoute => 'మార్గం ద్వారా';

  @override
  String get searchByTrainNo => 'రైలు నంబర్ ద్వారా';

  @override
  String get searchByMetro => 'Metro';

  @override
  String get fieldFrom => 'ఎక్కడ నుండి';

  @override
  String get fieldTo => 'ఎక్కడికి';

  @override
  String get selectStation => 'స్టేషన్ ఎంచుకోండి';

  @override
  String get searchTrains => 'రైళ్లను వెతకండి';

  @override
  String get hintTrainNumber => 'రైలు నంబర్ నమోదు చేయండి (ఉదా. 12951)';

  @override
  String get hintSearchAny => 'రైలు పేరు, నంబర్ లేదా స్టేషన్ వెతకండి';

  @override
  String get searchCityStationCode => 'నగరం, స్టేషన్ లేదా కోడ్ వెతకండి';

  @override
  String get selectOrigin => 'బయలుదేరే స్టేషన్ ఎంచుకోండి';

  @override
  String get selectDestination => 'గమ్య స్టేషన్ ఎంచుకోండి';

  @override
  String get sectionRecent => 'ఇటీవలివి';

  @override
  String get sectionPopular => 'ప్రసిద్ధ స్టేషన్లు';

  @override
  String get filterAllTrains => 'అన్ని రైళ్లు';

  @override
  String get filterNearby => 'సమీపంలో';

  @override
  String get filterRunningStatus => 'రన్నింగ్ స్టేటస్';

  @override
  String get filterPnrStatus => 'PNR స్టేటస్';

  @override
  String get filterLiveMap => 'లైవ్ మ్యాప్';

  @override
  String get filterExpress => 'ఎక్స్‌ప్రెస్';

  @override
  String get filterSuperfast => 'సూపర్‌ఫాస్ట్';

  @override
  String get filterPassenger => 'పాసింజర్';

  @override
  String get filterOnTime => 'సమయానికి';

  @override
  String get filterDelayed => 'ఆలస్యం';

  @override
  String countDepartures(int count) {
    return '$count రాబోయే బయలుదేరడాలు';
  }

  @override
  String countNearYou(int count) {
    return 'మీ దగ్గర $count రైళ్లు';
  }

  @override
  String countRunning(int count) {
    return '$count రైళ్లు నడుస్తున్నాయి';
  }

  @override
  String countOnRoute(int count, Object from, Object to) {
    return '$count రైళ్లు · $from → $to';
  }

  @override
  String countMatching(int count, Object query) {
    return '\"$query\" కి సరిపోలే $count';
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
  String get noTrainsMatch => 'మీ ఫిల్టర్‌లకు సరిపోలే రైళ్లు లేవు';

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
  String get statusOnTime => 'సమయానికి';

  @override
  String statusDelayedMin(int minutes) {
    return '$minutes నిమిషాలు ఆలస్యం';
  }

  @override
  String platformAndEta(Object platform, int minutes) {
    return 'PF $platform · $minutes నిమిషాల్లో';
  }

  @override
  String get platformTba => 'ప్లాట్‌ఫారమ్ ప్రకటించలేదు';

  @override
  String get liveGps => 'లైవ్ GPS';

  @override
  String get pantry => 'పాంట్రీ';

  @override
  String get acThreeTier => 'AC 3-టైర్';

  @override
  String get acTwoTier => 'AC 2-టైర్';

  @override
  String scheduledDays(Object days) {
    return 'షెడ్యూల్ · $days';
  }

  @override
  String get runsDaily => 'ప్రతిరోజూ';

  @override
  String get bookTitle => 'మీ టికెట్ బుక్ చేయండి';

  @override
  String get bookBody => 'రిజర్వేషన్ అధికారిక IRCTC పోర్టల్‌లో జరుగుతుంది.';

  @override
  String get bookCta => 'IRCTC కి కొనసాగించండి';

  @override
  String get bookSheetTitle => 'IRCTC లో బుక్ చేయండి';

  @override
  String get bookSheetBody =>
      'టికెట్ బుకింగ్ అధికారిక IRCTC పోర్టల్‌లో జరుగుతుంది.';

  @override
  String get bookOpening => 'IRCTC తెరుస్తోంది — అనుసంధానం త్వరలో';

  @override
  String get cancel => 'రద్దు చేయి';

  @override
  String get tryAgain => 'మళ్లీ ప్రయత్నించండి';

  @override
  String get gotIt => 'అర్థమైంది';

  @override
  String get pnrHint => '10 అంకెల PNR';

  @override
  String get pnrCheckCta => 'PNR స్టేటస్ చూడండి';

  @override
  String get pnrNotFoundTitle => 'PNR కనబడలేదు';

  @override
  String pnrNotFoundBody(Object pnr) {
    return 'PNR $pnr కనుగొనలేకపోయాము. మీ టికెట్‌పై ఉన్న 10 అంకెల నంబర్ సరిచూసి మళ్లీ ప్రయత్నించండి.';
  }

  @override
  String get pnrSampleTip =>
      'సూచన: లైవ్ ఉదాహరణ చూడటానికి పైన ఉన్న నమూనాను నొక్కండి.';

  @override
  String get pnrSampleConfirmed => 'కన్ఫర్మ్';

  @override
  String get pnrSampleWaitlisted => 'వెయిటింగ్ లిస్ట్';

  @override
  String get pnrSampleMixed => 'మిశ్రమం';

  @override
  String get checkBackLaterTitle => 'తర్వాత చూడండి';

  @override
  String get pnrQuotaBody =>
      'నెలవారీ అభ్యర్థన పరిమితి చేరుకోవడంతో లైవ్ PNR సమాచారం తాత్కాలికంగా అందుబాటులో లేదు. తర్వాత ప్రయత్నించండి.';

  @override
  String get routeUnavailableTitle => 'మార్గం అందుబాటులో లేదు';

  @override
  String routeUnavailableGeneric(Object number) {
    return 'రైలు $number మార్గాన్ని లోడ్ చేయలేకపోయాము.';
  }

  @override
  String get routeUnavailableNotConnected =>
      'ఈ బిల్డ్‌లో లైవ్ మార్గ డేటా ఇంకా అనుసంధానించబడలేదు.';

  @override
  String get routeUnavailableQuota =>
      'లైవ్ రైల్వే డేటా తాత్కాలికంగా అందుబాటులో లేదు. తర్వాత చూడండి.';

  @override
  String routeUnavailableInconsistent(Object number) {
    return 'రైలు $number మార్గ డేటా అస్థిరంగా కనిపిస్తోంది, కాబట్టి చూపడం లేదు.';
  }

  @override
  String liveTimelineStations(int count) {
    return 'లైవ్ టైమ్‌లైన్ · $count స్టేషన్లు';
  }

  @override
  String get destinationAlarm => 'గమ్యస్థాన అలారం';

  @override
  String get coachPosition => 'కోచ్ స్థానం';

  @override
  String get setAlarm => 'అలారం సెట్ చేయి';

  @override
  String get unableToFetchRoute =>
      'మార్గాన్ని పొందలేకపోయాము. కనెక్షన్ సరిచూడండి.';

  @override
  String get settingsTitle => 'సెట్టింగ్‌లు';

  @override
  String get sectionAppearance => 'రూపం';

  @override
  String get themeSystem => 'సిస్టమ్';

  @override
  String get themeLight => 'లైట్';

  @override
  String get themeDark => 'డార్క్';

  @override
  String get appearanceHint =>
      'My Train ఎలా కనిపించాలో ఎంచుకోండి. \"సిస్టమ్\" మీ పరికర సెట్టింగ్‌ను అనుసరిస్తుంది.';

  @override
  String get sectionLanguage => 'భాష';

  @override
  String get language => 'భాష';

  @override
  String get sectionAbout => 'యాప్ గురించి';

  @override
  String aboutVersion(Object version) {
    return 'వెర్షన్ $version';
  }

  @override
  String get aboutCoverage => 'కవరేజ్';

  @override
  String aboutCoverageValue(Object count) {
    return '$count రైల్వే స్టేషన్లు';
  }

  @override
  String get aboutStationData => 'స్టేషన్ డేటా';

  @override
  String get chooseLanguage => 'భాష ఎంచుకోండి';

  @override
  String get chooseLanguageSubtitle =>
      'My Train ను ఏ భాషలో చదవాలనుకుంటున్నారో ఎంచుకోండి.';

  @override
  String get submit => 'సమర్పించు';

  @override
  String languageChanged(Object language) {
    return 'భాష $language కి సెట్ చేయబడింది';
  }

  @override
  String platformNumber(Object platform) {
    return 'ప్లాట్‌ఫారమ్ $platform';
  }

  @override
  String get weekdayLetters => 'ఆది,సోమ,మంగ,బుధ,గురు,శుక్ర,శని';

  @override
  String get weekdayLettersCompact => 'S,M,T,W,T,F,S';

  @override
  String runsUntil(Object date) {
    return '$date వరకు నడుస్తుంది';
  }
}
