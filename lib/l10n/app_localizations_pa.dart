// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Panjabi Punjabi (`pa`).
class L10nPa extends L10n {
  L10nPa([String locale = 'pa']) : super(locale);

  @override
  String get appName => 'My Train';

  @override
  String get navTrack => 'ਟਰੈਕ';

  @override
  String get navPnr => 'PNR';

  @override
  String get navBook => 'ਬੁਕਿੰਗ';

  @override
  String get navProfile => 'ਪ੍ਰੋਫਾਈਲ';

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
  String get heroTitle => 'ਆਪਣੇ ਅਗਲੇ ਸਫ਼ਰ ਨੂੰ ਟਰੈਕ ਕਰੋ';

  @override
  String get heroSubtitle =>
      'ਪੂਰੇ ਭਾਰਤ ਵਿੱਚ ਲਾਈਵ ਸਥਿਤੀ, PNR ਅਤੇ ਪਲੇਟਫਾਰਮ ਜਾਣਕਾਰੀ';

  @override
  String get nearestStation => 'ਨੇੜਲਾ ਸਟੇਸ਼ਨ';

  @override
  String get usingNearestStation => 'ਨੇੜਲਾ ਸਟੇਸ਼ਨ ਵਰਤਿਆ ਜਾ ਰਿਹਾ ਹੈ';

  @override
  String get searchByRoute => 'ਰੂਟ ਅਨੁਸਾਰ';

  @override
  String get searchByTrainNo => 'ਗੱਡੀ ਨੰਬਰ ਅਨੁਸਾਰ';

  @override
  String get searchByMetro => 'Metro';

  @override
  String get fieldFrom => 'ਕਿੱਥੋਂ';

  @override
  String get fieldTo => 'ਕਿੱਥੇ';

  @override
  String get selectStation => 'ਸਟੇਸ਼ਨ ਚੁਣੋ';

  @override
  String get searchTrains => 'ਗੱਡੀਆਂ ਲੱਭੋ';

  @override
  String get hintTrainNumber => 'ਗੱਡੀ ਨੰਬਰ ਦਰਜ ਕਰੋ (ਜਿਵੇਂ 12951)';

  @override
  String get hintSearchAny => 'ਗੱਡੀ ਦਾ ਨਾਮ, ਨੰਬਰ ਜਾਂ ਸਟੇਸ਼ਨ ਲੱਭੋ';

  @override
  String get searchCityStationCode => 'ਸ਼ਹਿਰ, ਸਟੇਸ਼ਨ ਜਾਂ ਕੋਡ ਲੱਭੋ';

  @override
  String get selectOrigin => 'ਰਵਾਨਗੀ ਸਟੇਸ਼ਨ ਚੁਣੋ';

  @override
  String get selectDestination => 'ਮੰਜ਼ਿਲ ਸਟੇਸ਼ਨ ਚੁਣੋ';

  @override
  String get sectionRecent => 'ਹਾਲੀਆ';

  @override
  String get sectionPopular => 'ਪ੍ਰਸਿੱਧ ਸਟੇਸ਼ਨ';

  @override
  String get filterAllTrains => 'ਸਾਰੀਆਂ ਗੱਡੀਆਂ';

  @override
  String get filterNearby => 'ਨੇੜੇ';

  @override
  String get filterRunningStatus => 'ਚੱਲਣ ਦੀ ਸਥਿਤੀ';

  @override
  String get filterPnrStatus => 'PNR ਸਥਿਤੀ';

  @override
  String get filterLiveMap => 'ਲਾਈਵ ਨਕਸ਼ਾ';

  @override
  String get filterExpress => 'ਐਕਸਪ੍ਰੈਸ';

  @override
  String get filterSuperfast => 'ਸੁਪਰਫਾਸਟ';

  @override
  String get filterPassenger => 'ਪੈਸੰਜਰ';

  @override
  String get filterOnTime => 'ਸਮੇਂ ਸਿਰ';

  @override
  String get filterDelayed => 'ਦੇਰੀ';

  @override
  String countDepartures(int count) {
    return '$count ਆਉਣ ਵਾਲੀਆਂ ਰਵਾਨਗੀਆਂ';
  }

  @override
  String countNearYou(int count) {
    return 'ਤੁਹਾਡੇ ਨੇੜੇ $count ਗੱਡੀਆਂ';
  }

  @override
  String countRunning(int count) {
    return '$count ਗੱਡੀਆਂ ਚੱਲ ਰਹੀਆਂ ਹਨ';
  }

  @override
  String countOnRoute(int count, Object from, Object to) {
    return '$count ਗੱਡੀਆਂ · $from → $to';
  }

  @override
  String countMatching(int count, Object query) {
    return '\"$query\" ਨਾਲ ਮੇਲ ਖਾਂਦੀਆਂ $count';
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
  String get noTrainsMatch => 'ਤੁਹਾਡੇ ਫਿਲਟਰਾਂ ਨਾਲ ਕੋਈ ਗੱਡੀ ਮੇਲ ਨਹੀਂ ਖਾਂਦੀ';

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
  String get statusOnTime => 'ਸਮੇਂ ਸਿਰ';

  @override
  String statusDelayedMin(int minutes) {
    return '$minutes ਮਿੰਟ ਦੇਰੀ';
  }

  @override
  String platformAndEta(Object platform, int minutes) {
    return 'PF $platform · $minutes ਮਿੰਟ ਵਿੱਚ';
  }

  @override
  String get platformTba => 'ਪਲੇਟਫਾਰਮ ਐਲਾਨ ਨਹੀਂ ਹੋਇਆ';

  @override
  String get liveGps => 'ਲਾਈਵ GPS';

  @override
  String get pantry => 'ਪੈਂਟਰੀ';

  @override
  String get acThreeTier => 'AC 3-ਟੀਅਰ';

  @override
  String get acTwoTier => 'AC 2-ਟੀਅਰ';

  @override
  String scheduledDays(Object days) {
    return 'ਨਿਰਧਾਰਿਤ · $days';
  }

  @override
  String get runsDaily => 'ਰੋਜ਼ਾਨਾ';

  @override
  String get bookTitle => 'ਆਪਣੀ ਟਿਕਟ ਬੁੱਕ ਕਰੋ';

  @override
  String get bookBody => 'ਰਿਜ਼ਰਵੇਸ਼ਨ ਸਰਕਾਰੀ IRCTC ਪੋਰਟਲ \'ਤੇ ਹੁੰਦੀ ਹੈ।';

  @override
  String get bookCta => 'IRCTC \'ਤੇ ਜਾਰੀ ਰੱਖੋ';

  @override
  String get bookSheetTitle => 'IRCTC \'ਤੇ ਬੁੱਕ ਕਰੋ';

  @override
  String get bookSheetBody => 'ਟਿਕਟ ਬੁਕਿੰਗ ਸਰਕਾਰੀ IRCTC ਪੋਰਟਲ \'ਤੇ ਹੁੰਦੀ ਹੈ।';

  @override
  String get bookOpening => 'IRCTC ਖੁੱਲ੍ਹ ਰਿਹਾ ਹੈ — ਏਕੀਕਰਨ ਜਲਦੀ';

  @override
  String get cancel => 'ਰੱਦ ਕਰੋ';

  @override
  String get tryAgain => 'ਦੁਬਾਰਾ ਕੋਸ਼ਿਸ਼ ਕਰੋ';

  @override
  String get gotIt => 'ਸਮਝ ਗਿਆ';

  @override
  String get pnrHint => '10 ਅੰਕਾਂ ਦਾ PNR';

  @override
  String get pnrCheckCta => 'PNR ਸਥਿਤੀ ਵੇਖੋ';

  @override
  String get pnrNotFoundTitle => 'PNR ਨਹੀਂ ਮਿਲਿਆ';

  @override
  String pnrNotFoundBody(Object pnr) {
    return 'PNR $pnr ਨਹੀਂ ਮਿਲਿਆ। ਆਪਣੀ ਟਿਕਟ \'ਤੇ 10 ਅੰਕਾਂ ਦਾ ਨੰਬਰ ਜਾਂਚੋ ਅਤੇ ਦੁਬਾਰਾ ਕੋਸ਼ਿਸ਼ ਕਰੋ।';
  }

  @override
  String get pnrSampleTip =>
      'ਸੁਝਾਅ: ਲਾਈਵ ਉਦਾਹਰਨ ਵੇਖਣ ਲਈ ਉੱਪਰ ਦਿੱਤੇ ਨਮੂਨੇ \'ਤੇ ਟੈਪ ਕਰੋ।';

  @override
  String get pnrSampleConfirmed => 'ਪੱਕਾ';

  @override
  String get pnrSampleWaitlisted => 'ਵੇਟਿੰਗ ਲਿਸਟ';

  @override
  String get pnrSampleMixed => 'ਮਿਸ਼ਰਤ';

  @override
  String get checkBackLaterTitle => 'ਬਾਅਦ ਵਿੱਚ ਵੇਖੋ';

  @override
  String get pnrQuotaBody =>
      'ਮਹੀਨਾਵਾਰ ਬੇਨਤੀ ਸੀਮਾ ਪੂਰੀ ਹੋਣ ਕਾਰਨ ਲਾਈਵ PNR ਜਾਣਕਾਰੀ ਹਾਲੇ ਉਪਲਬਧ ਨਹੀਂ। ਕਿਰਪਾ ਕਰਕੇ ਬਾਅਦ ਵਿੱਚ ਕੋਸ਼ਿਸ਼ ਕਰੋ।';

  @override
  String get routeUnavailableTitle => 'ਰੂਟ ਉਪਲਬਧ ਨਹੀਂ';

  @override
  String routeUnavailableGeneric(Object number) {
    return 'ਗੱਡੀ $number ਦਾ ਰੂਟ ਲੋਡ ਨਹੀਂ ਹੋ ਸਕਿਆ।';
  }

  @override
  String get routeUnavailableNotConnected =>
      'ਇਸ ਬਿਲਡ ਵਿੱਚ ਲਾਈਵ ਰੂਟ ਡਾਟਾ ਹਾਲੇ ਜੁੜਿਆ ਨਹੀਂ ਹੈ।';

  @override
  String get routeUnavailableQuota =>
      'ਲਾਈਵ ਰੇਲਵੇ ਡਾਟਾ ਹਾਲੇ ਉਪਲਬਧ ਨਹੀਂ। ਕਿਰਪਾ ਕਰਕੇ ਬਾਅਦ ਵਿੱਚ ਵੇਖੋ।';

  @override
  String routeUnavailableInconsistent(Object number) {
    return 'ਗੱਡੀ $number ਦਾ ਰੂਟ ਡਾਟਾ ਅਸੰਗਤ ਲੱਗਦਾ ਹੈ, ਇਸ ਲਈ ਨਹੀਂ ਦਿਖਾਇਆ ਜਾ ਰਿਹਾ।';
  }

  @override
  String liveTimelineStations(int count) {
    return 'ਲਾਈਵ ਟਾਈਮਲਾਈਨ · $count ਸਟੇਸ਼ਨ';
  }

  @override
  String get destinationAlarm => 'ਮੰਜ਼ਿਲ ਅਲਾਰਮ';

  @override
  String get coachPosition => 'ਕੋਚ ਸਥਿਤੀ';

  @override
  String get setAlarm => 'ਅਲਾਰਮ ਲਗਾਓ';

  @override
  String get unableToFetchRoute => 'ਰੂਟ ਪ੍ਰਾਪਤ ਨਹੀਂ ਹੋ ਸਕਿਆ। ਕਨੈਕਸ਼ਨ ਜਾਂਚੋ।';

  @override
  String get settingsTitle => 'ਸੈਟਿੰਗਾਂ';

  @override
  String get sectionAppearance => 'ਦਿੱਖ';

  @override
  String get themeSystem => 'ਸਿਸਟਮ';

  @override
  String get themeLight => 'ਲਾਈਟ';

  @override
  String get themeDark => 'ਡਾਰਕ';

  @override
  String get appearanceHint =>
      'My Train ਕਿਹੋ ਜਿਹਾ ਦਿਖੇ ਚੁਣੋ। \"ਸਿਸਟਮ\" ਤੁਹਾਡੇ ਡਿਵਾਈਸ ਦੀ ਸੈਟਿੰਗ ਮੰਨਦਾ ਹੈ।';

  @override
  String get sectionLanguage => 'ਭਾਸ਼ਾ';

  @override
  String get language => 'ਭਾਸ਼ਾ';

  @override
  String get sectionAbout => 'ਐਪ ਬਾਰੇ';

  @override
  String aboutVersion(Object version) {
    return 'ਵਰਜਨ $version';
  }

  @override
  String get aboutCoverage => 'ਕਵਰੇਜ';

  @override
  String aboutCoverageValue(Object count) {
    return '$count ਰੇਲਵੇ ਸਟੇਸ਼ਨ';
  }

  @override
  String get aboutStationData => 'ਸਟੇਸ਼ਨ ਡਾਟਾ';

  @override
  String get chooseLanguage => 'ਭਾਸ਼ਾ ਚੁਣੋ';

  @override
  String get chooseLanguageSubtitle =>
      'My Train ਕਿਸ ਭਾਸ਼ਾ ਵਿੱਚ ਪੜ੍ਹਨਾ ਚਾਹੁੰਦੇ ਹੋ ਚੁਣੋ।';

  @override
  String get submit => 'ਜਮ੍ਹਾਂ ਕਰੋ';

  @override
  String languageChanged(Object language) {
    return 'ਭਾਸ਼ਾ $language \'ਤੇ ਸੈੱਟ ਕੀਤੀ';
  }

  @override
  String platformNumber(Object platform) {
    return 'ਪਲੇਟਫਾਰਮ $platform';
  }

  @override
  String get weekdayLetters => 'ਐ,ਸੋ,ਮੰ,ਬੁੱ,ਵੀ,ਸ਼ੁੱ,ਸ਼';

  @override
  String get weekdayLettersCompact => 'S,M,T,W,T,F,S';

  @override
  String runsUntil(Object date) {
    return '$date ਤੱਕ ਚੱਲਦੀ ਹੈ';
  }
}
