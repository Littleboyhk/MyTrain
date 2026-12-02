// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Oriya (`or`).
class L10nOr extends L10n {
  L10nOr([String locale = 'or']) : super(locale);

  @override
  String get appName => 'My Train';

  @override
  String get navTrack => 'ଟ୍ରାକ୍';

  @override
  String get navPnr => 'PNR';

  @override
  String get navBook => 'ବୁକିଂ';

  @override
  String get navProfile => 'ପ୍ରୋଫାଇଲ୍';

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
  String get heroTitle => 'ଆପଣଙ୍କ ପରବର୍ତ୍ତୀ ଯାତ୍ରା ଟ୍ରାକ୍ କରନ୍ତୁ';

  @override
  String get heroSubtitle => 'ସମଗ୍ର ଭାରତରେ ଲାଇଭ୍ ସ୍ଥିତି, PNR ଓ ପ୍ଲାଟଫର୍ମ ସୂଚନା';

  @override
  String get nearestStation => 'ନିକଟତମ ଷ୍ଟେଶନ';

  @override
  String get usingNearestStation => 'ନିକଟତମ ଷ୍ଟେଶନ ବ୍ୟବହାର ହେଉଛି';

  @override
  String get searchByRoute => 'ମାର୍ଗ ଅନୁଯାୟୀ';

  @override
  String get searchByTrainNo => 'ଟ୍ରେନ୍ ନମ୍ବର ଅନୁଯାୟୀ';

  @override
  String get searchByMetro => 'Metro';

  @override
  String get fieldFrom => 'କେଉଁଠାରୁ';

  @override
  String get fieldTo => 'କେଉଁଠାକୁ';

  @override
  String get selectStation => 'ଷ୍ଟେଶନ ବାଛନ୍ତୁ';

  @override
  String get searchTrains => 'ଟ୍ରେନ୍ ଖୋଜନ୍ତୁ';

  @override
  String get hintTrainNumber => 'ଟ୍ରେନ୍ ନମ୍ବର ଦିଅନ୍ତୁ (ଯଥା 12951)';

  @override
  String get hintSearchAny => 'ଟ୍ରେନ୍ ନାମ, ନମ୍ବର କିମ୍ବା ଷ୍ଟେଶନ ଖୋଜନ୍ତୁ';

  @override
  String get searchCityStationCode => 'ସହର, ଷ୍ଟେଶନ କିମ୍ବା କୋଡ୍ ଖୋଜନ୍ତୁ';

  @override
  String get selectOrigin => 'ପ୍ରସ୍ଥାନ ଷ୍ଟେଶନ ବାଛନ୍ତୁ';

  @override
  String get selectDestination => 'ଗନ୍ତବ୍ୟ ଷ୍ଟେଶନ ବାଛନ୍ତୁ';

  @override
  String get sectionRecent => 'ସାମ୍ପ୍ରତିକ';

  @override
  String get sectionPopular => 'ଲୋକପ୍ରିୟ ଷ୍ଟେଶନ';

  @override
  String get filterAllTrains => 'ସମସ୍ତ ଟ୍ରେନ୍';

  @override
  String get filterNearby => 'ନିକଟରେ';

  @override
  String get filterRunningStatus => 'ଚଳାଚଳ ସ୍ଥିତି';

  @override
  String get filterPnrStatus => 'PNR ସ୍ଥିତି';

  @override
  String get filterLiveMap => 'ଲାଇଭ୍ ମ୍ୟାପ୍';

  @override
  String get filterExpress => 'ଏକ୍ସପ୍ରେସ୍';

  @override
  String get filterSuperfast => 'ସୁପରଫାସ୍ଟ';

  @override
  String get filterPassenger => 'ପାସେଞ୍ଜର୍';

  @override
  String get filterOnTime => 'ସମୟରେ';

  @override
  String get filterDelayed => 'ବିଳମ୍ବ';

  @override
  String countDepartures(int count) {
    return '$count ଆଗାମୀ ପ୍ରସ୍ଥାନ';
  }

  @override
  String countNearYou(int count) {
    return 'ଆପଣଙ୍କ ନିକଟରେ $count ଟ୍ରେନ୍';
  }

  @override
  String countRunning(int count) {
    return '$count ଟ୍ରେନ୍ ଚାଲୁଛି';
  }

  @override
  String countOnRoute(int count, Object from, Object to) {
    return '$count ଟ୍ରେନ୍ · $from → $to';
  }

  @override
  String countMatching(int count, Object query) {
    return '\"$query\" ସହ ମେଳ ହେଉଥିବା $count';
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
  String get noTrainsMatch => 'ଆପଣଙ୍କ ଫିଲ୍ଟର ସହ କୌଣସି ଟ୍ରେନ୍ ମେଳ ହେଉନାହିଁ';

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
  String get statusOnTime => 'ସମୟରେ';

  @override
  String statusDelayedMin(int minutes) {
    return '$minutes ମିନିଟ୍ ବିଳମ୍ବ';
  }

  @override
  String platformAndEta(Object platform, int minutes) {
    return 'PF $platform · $minutes ମିନିଟ୍‌ରେ';
  }

  @override
  String get platformTba => 'ପ୍ଲାଟଫର୍ମ ଘୋଷଣା ହୋଇନାହିଁ';

  @override
  String get liveGps => 'ଲାଇଭ୍ GPS';

  @override
  String get pantry => 'ପାନ୍ଟ୍ରି';

  @override
  String get acThreeTier => 'AC 3-ଟାୟାର';

  @override
  String get acTwoTier => 'AC 2-ଟାୟାର';

  @override
  String scheduledDays(Object days) {
    return 'ନିର୍ଧାରିତ · $days';
  }

  @override
  String get runsDaily => 'ପ୍ରତିଦିନ';

  @override
  String get bookTitle => 'ଆପଣଙ୍କ ଟିକଟ ବୁକ୍ କରନ୍ତୁ';

  @override
  String get bookBody => 'ସଂରକ୍ଷଣ ସରକାରୀ IRCTC ପୋର୍ଟାଲରେ ହୁଏ।';

  @override
  String get bookCta => 'IRCTC କୁ ଆଗେଇ ଯାଆନ୍ତୁ';

  @override
  String get bookSheetTitle => 'IRCTC ରେ ବୁକ୍ କରନ୍ତୁ';

  @override
  String get bookSheetBody => 'ଟିକଟ ବୁକିଂ ସରକାରୀ IRCTC ପୋର୍ଟାଲରେ ହୁଏ।';

  @override
  String get bookOpening => 'IRCTC ଖୋଲୁଛି — ସଂଯୋଗ ଶୀଘ୍ର ଆସୁଛି';

  @override
  String get cancel => 'ବାତିଲ୍ କରନ୍ତୁ';

  @override
  String get tryAgain => 'ପୁଣି ଚେଷ୍ଟା କରନ୍ତୁ';

  @override
  String get gotIt => 'ବୁଝିଲି';

  @override
  String get pnrHint => '10 ଅଙ୍କର PNR';

  @override
  String get pnrCheckCta => 'PNR ସ୍ଥିତି ଦେଖନ୍ତୁ';

  @override
  String get pnrNotFoundTitle => 'PNR ମିଳିଲା ନାହିଁ';

  @override
  String pnrNotFoundBody(Object pnr) {
    return 'PNR $pnr ମିଳିଲା ନାହିଁ। ଆପଣଙ୍କ ଟିକଟରେ ଥିବା 10 ଅଙ୍କର ନମ୍ବର ଯାଞ୍ଚ କରି ପୁଣି ଚେଷ୍ଟା କରନ୍ତୁ।';
  }

  @override
  String get pnrSampleTip =>
      'ପରାମର୍ଶ: ଲାଇଭ୍ ଉଦାହରଣ ଦେଖିବାକୁ ଉପରର ନମୁନାରେ ଟ୍ୟାପ୍ କରନ୍ତୁ।';

  @override
  String get pnrSampleConfirmed => 'ନିଶ୍ଚିତ';

  @override
  String get pnrSampleWaitlisted => 'ଅପେକ୍ଷା ତାଲିକା';

  @override
  String get pnrSampleMixed => 'ମିଶ୍ରିତ';

  @override
  String get checkBackLaterTitle => 'ପରେ ଦେଖନ୍ତୁ';

  @override
  String get pnrQuotaBody =>
      'ମାସିକ ଅନୁରୋଧ ସୀମା ପୂରଣ ହେବାରୁ ଲାଇଭ୍ PNR ସୂଚନା ଅସ୍ଥାୟୀ ଭାବେ ଉପଲବ୍ଧ ନାହିଁ। ପରେ ଚେଷ୍ଟା କରନ୍ତୁ।';

  @override
  String get routeUnavailableTitle => 'ମାର୍ଗ ଉପଲବ୍ଧ ନାହିଁ';

  @override
  String routeUnavailableGeneric(Object number) {
    return 'ଟ୍ରେନ୍ $number ର ମାର୍ଗ ଲୋଡ୍ ହୋଇପାରିଲା ନାହିଁ।';
  }

  @override
  String get routeUnavailableNotConnected =>
      'ଏହି ବିଲ୍ଡରେ ଲାଇଭ୍ ମାର୍ଗ ଡାଟା ଏପର୍ଯ୍ୟନ୍ତ ସଂଯୁକ୍ତ ନାହିଁ।';

  @override
  String get routeUnavailableQuota =>
      'ଲାଇଭ୍ ରେଳବାଇ ଡାଟା ଅସ୍ଥାୟୀ ଭାବେ ଉପଲବ୍ଧ ନାହିଁ। ପରେ ଦେଖନ୍ତୁ।';

  @override
  String routeUnavailableInconsistent(Object number) {
    return 'ଟ୍ରେନ୍ $number ର ମାର୍ଗ ଡାଟା ଅସଙ୍ଗତ ଲାଗୁଛି, ତେଣୁ ଦେଖାଯାଉନାହିଁ।';
  }

  @override
  String liveTimelineStations(int count) {
    return 'ଲାଇଭ୍ ଟାଇମ୍‌ଲାଇନ୍ · $count ଷ୍ଟେଶନ';
  }

  @override
  String get destinationAlarm => 'ଗନ୍ତବ୍ୟ ଆଲାର୍ମ';

  @override
  String get coachPosition => 'କୋଚ୍ ସ୍ଥାନ';

  @override
  String get setAlarm => 'ଆଲାର୍ମ ସେଟ୍ କରନ୍ତୁ';

  @override
  String get unableToFetchRoute => 'ମାର୍ଗ ଆଣିହେଲା ନାହିଁ। ସଂଯୋଗ ଯାଞ୍ଚ କରନ୍ତୁ।';

  @override
  String get settingsTitle => 'ସେଟିଂସ୍';

  @override
  String get sectionAppearance => 'ରୂପ';

  @override
  String get themeSystem => 'ସିଷ୍ଟମ୍';

  @override
  String get themeLight => 'ଲାଇଟ୍';

  @override
  String get themeDark => 'ଡାର୍କ';

  @override
  String get appearanceHint =>
      'My Train କେମିତି ଦେଖାଯିବ ବାଛନ୍ତୁ। \"ସିଷ୍ଟମ୍\" ଆପଣଙ୍କ ଡିଭାଇସର ସେଟିଂ ଅନୁସରଣ କରେ।';

  @override
  String get sectionLanguage => 'ଭାଷା';

  @override
  String get language => 'ଭାଷା';

  @override
  String get sectionAbout => 'ଆପ୍ ବିଷୟରେ';

  @override
  String aboutVersion(Object version) {
    return 'ସଂସ୍କରଣ $version';
  }

  @override
  String get aboutCoverage => 'କଭରେଜ୍';

  @override
  String aboutCoverageValue(Object count) {
    return '$count ରେଳ ଷ୍ଟେଶନ';
  }

  @override
  String get aboutStationData => 'ଷ୍ଟେଶନ ଡାଟା';

  @override
  String get chooseLanguage => 'ଭାଷା ବାଛନ୍ତୁ';

  @override
  String get chooseLanguageSubtitle =>
      'My Train କେଉଁ ଭାଷାରେ ପଢ଼ିବାକୁ ଚାହାଁନ୍ତି ବାଛନ୍ତୁ।';

  @override
  String get submit => 'ଦାଖଲ କରନ୍ତୁ';

  @override
  String languageChanged(Object language) {
    return 'ଭାଷା $language କୁ ସେଟ୍ ହେଲା';
  }

  @override
  String platformNumber(Object platform) {
    return 'ପ୍ଲାଟଫର୍ମ $platform';
  }

  @override
  String get weekdayLetters => 'ରବି,ସୋମ,ମଙ୍ଗ,ବୁଧ,ଗୁରୁ,ଶୁକ୍ର,ଶନି';

  @override
  String get weekdayLettersCompact => 'S,M,T,W,T,F,S';

  @override
  String runsUntil(Object date) {
    return '$date ପର୍ଯ୍ୟନ୍ତ ଚାଲେ';
  }
}
