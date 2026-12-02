// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Kannada (`kn`).
class L10nKn extends L10n {
  L10nKn([String locale = 'kn']) : super(locale);

  @override
  String get appName => 'My Train';

  @override
  String get navTrack => 'ಟ್ರ್ಯಾಕ್';

  @override
  String get navPnr => 'PNR';

  @override
  String get navBook => 'ಬುಕಿಂಗ್';

  @override
  String get navProfile => 'ಪ್ರೊಫೈಲ್';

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
  String get heroTitle => 'ನಿಮ್ಮ ಮುಂದಿನ ಪ್ರಯಾಣವನ್ನು ಟ್ರ್ಯಾಕ್ ಮಾಡಿ';

  @override
  String get heroSubtitle =>
      'ಭಾರತದಾದ್ಯಂತ ಲೈವ್ ಸ್ಥಿತಿ, PNR ಮತ್ತು ಪ್ಲಾಟ್‌ಫಾರ್ಮ್ ಮಾಹಿತಿ';

  @override
  String get nearestStation => 'ಹತ್ತಿರದ ನಿಲ್ದಾಣ';

  @override
  String get usingNearestStation => 'ಹತ್ತಿರದ ನಿಲ್ದಾಣವನ್ನು ಬಳಸಲಾಗುತ್ತಿದೆ';

  @override
  String get searchByRoute => 'ಮಾರ್ಗದ ಮೂಲಕ';

  @override
  String get searchByTrainNo => 'ರೈಲು ಸಂಖ್ಯೆಯ ಮೂಲಕ';

  @override
  String get searchByMetro => 'Metro';

  @override
  String get fieldFrom => 'ಎಲ್ಲಿಂದ';

  @override
  String get fieldTo => 'ಎಲ್ಲಿಗೆ';

  @override
  String get selectStation => 'ನಿಲ್ದಾಣ ಆಯ್ಕೆಮಾಡಿ';

  @override
  String get searchTrains => 'ರೈಲುಗಳನ್ನು ಹುಡುಕಿ';

  @override
  String get hintTrainNumber => 'ರೈಲು ಸಂಖ್ಯೆ ನಮೂದಿಸಿ (ಉದಾ. 12951)';

  @override
  String get hintSearchAny => 'ರೈಲಿನ ಹೆಸರು, ಸಂಖ್ಯೆ ಅಥವಾ ನಿಲ್ದಾಣ ಹುಡುಕಿ';

  @override
  String get searchCityStationCode => 'ನಗರ, ನಿಲ್ದಾಣ ಅಥವಾ ಕೋಡ್ ಹುಡುಕಿ';

  @override
  String get selectOrigin => 'ಹೊರಡುವ ನಿಲ್ದಾಣ ಆಯ್ಕೆಮಾಡಿ';

  @override
  String get selectDestination => 'ತಲುಪುವ ನಿಲ್ದಾಣ ಆಯ್ಕೆಮಾಡಿ';

  @override
  String get sectionRecent => 'ಇತ್ತೀಚಿನ';

  @override
  String get sectionPopular => 'ಜನಪ್ರಿಯ ನಿಲ್ದಾಣಗಳು';

  @override
  String get filterAllTrains => 'ಎಲ್ಲಾ ರೈಲುಗಳು';

  @override
  String get filterNearby => 'ಹತ್ತಿರದಲ್ಲಿ';

  @override
  String get filterRunningStatus => 'ಚಾಲನಾ ಸ್ಥಿತಿ';

  @override
  String get filterPnrStatus => 'PNR ಸ್ಥಿತಿ';

  @override
  String get filterLiveMap => 'ಲೈವ್ ನಕ್ಷೆ';

  @override
  String get filterExpress => 'ಎಕ್ಸ್‌ಪ್ರೆಸ್';

  @override
  String get filterSuperfast => 'ಸೂಪರ್‌ಫಾಸ್ಟ್';

  @override
  String get filterPassenger => 'ಪ್ಯಾಸೆಂಜರ್';

  @override
  String get filterOnTime => 'ಸಮಯಕ್ಕೆ';

  @override
  String get filterDelayed => 'ವಿಳಂಬ';

  @override
  String countDepartures(int count) {
    return '$count ಮುಂದಿನ ನಿರ್ಗಮನಗಳು';
  }

  @override
  String countNearYou(int count) {
    return 'ನಿಮ್ಮ ಹತ್ತಿರ $count ರೈಲುಗಳು';
  }

  @override
  String countRunning(int count) {
    return '$count ರೈಲುಗಳು ಚಲಿಸುತ್ತಿವೆ';
  }

  @override
  String countOnRoute(int count, Object from, Object to) {
    return '$count ರೈಲುಗಳು · $from → $to';
  }

  @override
  String countMatching(int count, Object query) {
    return '\"$query\" ಗೆ ಹೊಂದುವ $count';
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
  String get noTrainsMatch => 'ನಿಮ್ಮ ಫಿಲ್ಟರ್‌ಗಳಿಗೆ ಯಾವುದೇ ರೈಲು ಹೊಂದುತ್ತಿಲ್ಲ';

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
  String get statusOnTime => 'ಸಮಯಕ್ಕೆ';

  @override
  String statusDelayedMin(int minutes) {
    return '$minutes ನಿಮಿಷ ವಿಳಂಬ';
  }

  @override
  String platformAndEta(Object platform, int minutes) {
    return 'PF $platform · $minutes ನಿಮಿಷದಲ್ಲಿ';
  }

  @override
  String get platformTba => 'ಪ್ಲಾಟ್‌ಫಾರ್ಮ್ ಘೋಷಿಸಿಲ್ಲ';

  @override
  String get liveGps => 'ಲೈವ್ GPS';

  @override
  String get pantry => 'ಪ್ಯಾಂಟ್ರಿ';

  @override
  String get acThreeTier => 'AC 3-ಟಯರ್';

  @override
  String get acTwoTier => 'AC 2-ಟಯರ್';

  @override
  String scheduledDays(Object days) {
    return 'ನಿಗದಿತ · $days';
  }

  @override
  String get runsDaily => 'ಪ್ರತಿದಿನ';

  @override
  String get bookTitle => 'ನಿಮ್ಮ ಟಿಕೆಟ್ ಬುಕ್ ಮಾಡಿ';

  @override
  String get bookBody =>
      'ಕಾಯ್ದಿರಿಸುವಿಕೆ ಅಧಿಕೃತ IRCTC ಪೋರ್ಟಲ್‌ನಲ್ಲಿ ನಡೆಯುತ್ತದೆ.';

  @override
  String get bookCta => 'IRCTC ಗೆ ಮುಂದುವರಿಯಿರಿ';

  @override
  String get bookSheetTitle => 'IRCTC ನಲ್ಲಿ ಬುಕ್ ಮಾಡಿ';

  @override
  String get bookSheetBody =>
      'ಟಿಕೆಟ್ ಬುಕಿಂಗ್ ಅಧಿಕೃತ IRCTC ಪೋರ್ಟಲ್‌ನಲ್ಲಿ ನಡೆಯುತ್ತದೆ.';

  @override
  String get bookOpening => 'IRCTC ತೆರೆಯುತ್ತಿದೆ — ಸಂಯೋಜನೆ ಶೀಘ್ರದಲ್ಲೇ';

  @override
  String get cancel => 'ರದ್ದುಮಾಡಿ';

  @override
  String get tryAgain => 'ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ';

  @override
  String get gotIt => 'ಅರ್ಥವಾಯಿತು';

  @override
  String get pnrHint => '10 ಅಂಕಿಯ PNR';

  @override
  String get pnrCheckCta => 'PNR ಸ್ಥಿತಿ ಪರಿಶೀಲಿಸಿ';

  @override
  String get pnrNotFoundTitle => 'PNR ಕಂಡುಬಂದಿಲ್ಲ';

  @override
  String pnrNotFoundBody(Object pnr) {
    return 'PNR $pnr ಸಿಗಲಿಲ್ಲ. ನಿಮ್ಮ ಟಿಕೆಟ್‌ನಲ್ಲಿರುವ 10 ಅಂಕಿಯ ಸಂಖ್ಯೆ ಪರಿಶೀಲಿಸಿ ಮತ್ತೆ ಪ್ರಯತ್ನಿಸಿ.';
  }

  @override
  String get pnrSampleTip =>
      'ಸಲಹೆ: ಲೈವ್ ಉದಾಹರಣೆ ನೋಡಲು ಮೇಲಿನ ಮಾದರಿಯನ್ನು ಟ್ಯಾಪ್ ಮಾಡಿ.';

  @override
  String get pnrSampleConfirmed => 'ಖಚಿತ';

  @override
  String get pnrSampleWaitlisted => 'ಕಾಯುವ ಪಟ್ಟಿ';

  @override
  String get pnrSampleMixed => 'ಮಿಶ್ರ';

  @override
  String get checkBackLaterTitle => 'ನಂತರ ಪರಿಶೀಲಿಸಿ';

  @override
  String get pnrQuotaBody =>
      'ಮಾಸಿಕ ವಿನಂತಿ ಮಿತಿ ತಲುಪಿದ್ದರಿಂದ ಲೈವ್ PNR ಮಾಹಿತಿ ತಾತ್ಕಾಲಿಕವಾಗಿ ಲಭ್ಯವಿಲ್ಲ. ನಂತರ ಪ್ರಯತ್ನಿಸಿ.';

  @override
  String get routeUnavailableTitle => 'ಮಾರ್ಗ ಲಭ್ಯವಿಲ್ಲ';

  @override
  String routeUnavailableGeneric(Object number) {
    return 'ರೈಲು $number ರ ಮಾರ್ಗ ಲೋಡ್ ಆಗಲಿಲ್ಲ.';
  }

  @override
  String get routeUnavailableNotConnected =>
      'ಈ ಬಿಲ್ಡ್‌ನಲ್ಲಿ ಲೈವ್ ಮಾರ್ಗ ಡೇಟಾ ಇನ್ನೂ ಸಂಪರ್ಕಗೊಂಡಿಲ್ಲ.';

  @override
  String get routeUnavailableQuota =>
      'ಲೈವ್ ರೈಲ್ವೆ ಡೇಟಾ ತಾತ್ಕಾಲಿಕವಾಗಿ ಲಭ್ಯವಿಲ್ಲ. ನಂತರ ಪರಿಶೀಲಿಸಿ.';

  @override
  String routeUnavailableInconsistent(Object number) {
    return 'ರೈಲು $number ರ ಮಾರ್ಗ ಡೇಟಾ ಅಸಂಗತವಾಗಿ ಕಾಣುತ್ತದೆ, ಆದ್ದರಿಂದ ತೋರಿಸಲಾಗಿಲ್ಲ.';
  }

  @override
  String liveTimelineStations(int count) {
    return 'ಲೈವ್ ಟೈಮ್‌ಲೈನ್ · $count ನಿಲ್ದಾಣಗಳು';
  }

  @override
  String get destinationAlarm => 'ಗಮ್ಯಸ್ಥಾನ ಅಲಾರಂ';

  @override
  String get coachPosition => 'ಕೋಚ್ ಸ್ಥಾನ';

  @override
  String get setAlarm => 'ಅಲಾರಂ ಹೊಂದಿಸಿ';

  @override
  String get unableToFetchRoute => 'ಮಾರ್ಗ ಪಡೆಯಲಾಗಲಿಲ್ಲ. ಸಂಪರ್ಕ ಪರಿಶೀಲಿಸಿ.';

  @override
  String get settingsTitle => 'ಸೆಟ್ಟಿಂಗ್‌ಗಳು';

  @override
  String get sectionAppearance => 'ಗೋಚರತೆ';

  @override
  String get themeSystem => 'ಸಿಸ್ಟಂ';

  @override
  String get themeLight => 'ಲೈಟ್';

  @override
  String get themeDark => 'ಡಾರ್ಕ್';

  @override
  String get appearanceHint =>
      'My Train ಹೇಗೆ ಕಾಣಬೇಕೆಂದು ಆಯ್ಕೆಮಾಡಿ. \"ಸಿಸ್ಟಂ\" ನಿಮ್ಮ ಸಾಧನದ ಸೆಟ್ಟಿಂಗ್ ಅನುಸರಿಸುತ್ತದೆ.';

  @override
  String get sectionLanguage => 'ಭಾಷೆ';

  @override
  String get language => 'ಭಾಷೆ';

  @override
  String get sectionAbout => 'ಅಪ್ಲಿಕೇಶನ್ ಬಗ್ಗೆ';

  @override
  String aboutVersion(Object version) {
    return 'ಆವೃತ್ತಿ $version';
  }

  @override
  String get aboutCoverage => 'ವ್ಯಾಪ್ತಿ';

  @override
  String aboutCoverageValue(Object count) {
    return '$count ರೈಲ್ವೆ ನಿಲ್ದಾಣಗಳು';
  }

  @override
  String get aboutStationData => 'ನಿಲ್ದಾಣ ಡೇಟಾ';

  @override
  String get chooseLanguage => 'ಭಾಷೆ ಆಯ್ಕೆಮಾಡಿ';

  @override
  String get chooseLanguageSubtitle =>
      'My Train ಅನ್ನು ಯಾವ ಭಾಷೆಯಲ್ಲಿ ಓದಬೇಕೆಂದು ಆಯ್ಕೆಮಾಡಿ.';

  @override
  String get submit => 'ಸಲ್ಲಿಸು';

  @override
  String languageChanged(Object language) {
    return 'ಭಾಷೆ $language ಗೆ ಹೊಂದಿಸಲಾಗಿದೆ';
  }

  @override
  String platformNumber(Object platform) {
    return 'ಪ್ಲಾಟ್‌ಫಾರ್ಮ್ $platform';
  }

  @override
  String get weekdayLetters => 'ಭಾ,ಸೋ,ಮ,ಬು,ಗು,ಶು,ಶ';

  @override
  String get weekdayLettersCompact => 'S,M,T,W,T,F,S';

  @override
  String runsUntil(Object date) {
    return '$date ವರೆಗೆ ಚಲಿಸುತ್ತದೆ';
  }
}
