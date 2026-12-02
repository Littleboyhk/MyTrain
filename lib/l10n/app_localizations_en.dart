// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class L10nEn extends L10n {
  L10nEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'My Train';

  @override
  String get navTrack => 'Track';

  @override
  String get navPnr => 'PNR';

  @override
  String get navBook => 'Book';

  @override
  String get navProfile => 'Profile';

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
  String get heroTitle => 'Track your next journey';

  @override
  String get heroSubtitle => 'Live status, PNR & platform info across India';

  @override
  String get nearestStation => 'Nearest Station';

  @override
  String get usingNearestStation => 'Using nearest station';

  @override
  String get searchByRoute => 'By Route';

  @override
  String get searchByTrainNo => 'By Train No.';

  @override
  String get searchByMetro => 'Metro';

  @override
  String get fieldFrom => 'FROM';

  @override
  String get fieldTo => 'TO';

  @override
  String get selectStation => 'Select station';

  @override
  String get searchTrains => 'Search Trains';

  @override
  String get hintTrainNumber => 'Enter train number (e.g. 12951)';

  @override
  String get hintSearchAny => 'Search train name, number or station';

  @override
  String get searchCityStationCode => 'Search city, station or code';

  @override
  String get selectOrigin => 'Select origin';

  @override
  String get selectDestination => 'Select destination';

  @override
  String get sectionRecent => 'RECENT';

  @override
  String get sectionPopular => 'POPULAR STATIONS';

  @override
  String get filterAllTrains => 'All Trains';

  @override
  String get filterNearby => 'Nearby';

  @override
  String get filterRunningStatus => 'Running Status';

  @override
  String get filterPnrStatus => 'PNR Status';

  @override
  String get filterLiveMap => 'Live Map';

  @override
  String get filterExpress => 'Express';

  @override
  String get filterSuperfast => 'Superfast';

  @override
  String get filterPassenger => 'Passenger';

  @override
  String get filterOnTime => 'On Time';

  @override
  String get filterDelayed => 'Delayed';

  @override
  String countDepartures(int count) {
    return '$count upcoming departures';
  }

  @override
  String countNearYou(int count) {
    return '$count trains near you';
  }

  @override
  String countRunning(int count) {
    return '$count trains running';
  }

  @override
  String countOnRoute(int count, Object from, Object to) {
    return '$count trains · $from → $to';
  }

  @override
  String countMatching(int count, Object query) {
    return '$count matching \"$query\"';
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
  String get noTrainsMatch => 'No trains match your filters';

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
  String get statusOnTime => 'On time';

  @override
  String statusDelayedMin(int minutes) {
    return 'Delayed ${minutes}m';
  }

  @override
  String platformAndEta(Object platform, int minutes) {
    return 'PF $platform · in $minutes min';
  }

  @override
  String get platformTba => 'Platform TBA';

  @override
  String get liveGps => 'Live GPS';

  @override
  String get pantry => 'Pantry';

  @override
  String get acThreeTier => 'AC 3-Tier';

  @override
  String get acTwoTier => 'AC 2-Tier';

  @override
  String scheduledDays(Object days) {
    return 'Scheduled · $days';
  }

  @override
  String get runsDaily => 'Daily';

  @override
  String get bookTitle => 'Book your tickets';

  @override
  String get bookBody =>
      'Reservations are handled on the official IRCTC portal.';

  @override
  String get bookCta => 'Continue to IRCTC';

  @override
  String get bookSheetTitle => 'Book on IRCTC';

  @override
  String get bookSheetBody =>
      'Ticket booking happens on the official IRCTC portal.';

  @override
  String get bookOpening => 'Opening IRCTC — integration coming soon';

  @override
  String get cancel => 'Cancel';

  @override
  String get tryAgain => 'Try again';

  @override
  String get gotIt => 'Got it';

  @override
  String get pnrHint => '10-digit PNR';

  @override
  String get pnrCheckCta => 'Check PNR Status';

  @override
  String get pnrNotFoundTitle => 'PNR not found';

  @override
  String pnrNotFoundBody(Object pnr) {
    return 'We couldn\'t find PNR $pnr. Double-check the 10-digit number on your ticket and try again.';
  }

  @override
  String get pnrSampleTip => 'Tip: tap a sample above to see a live example.';

  @override
  String get pnrSampleConfirmed => 'Confirmed';

  @override
  String get pnrSampleWaitlisted => 'Waitlisted';

  @override
  String get pnrSampleMixed => 'Mixed';

  @override
  String get checkBackLaterTitle => 'Check back later';

  @override
  String get pnrQuotaBody =>
      'Live PNR lookups are temporarily unavailable because the monthly request limit was reached. Please try again later.';

  @override
  String get routeUnavailableTitle => 'Route unavailable';

  @override
  String routeUnavailableGeneric(Object number) {
    return 'Couldn\'t load the route for train $number.';
  }

  @override
  String get routeUnavailableNotConnected =>
      'Live route data isn\'t connected in this build yet.';

  @override
  String get routeUnavailableQuota =>
      'Live railway data is temporarily unavailable. Please check back later.';

  @override
  String routeUnavailableInconsistent(Object number) {
    return 'Route data for train $number looks inconsistent, so it\'s not being shown.';
  }

  @override
  String liveTimelineStations(int count) {
    return 'LIVE TIMELINE · $count STATIONS';
  }

  @override
  String get destinationAlarm => 'Destination Alarm';

  @override
  String get coachPosition => 'Coach Position';

  @override
  String get setAlarm => 'Set Alarm';

  @override
  String get unableToFetchRoute =>
      'Unable to fetch route. Please check connection.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get sectionAppearance => 'APPEARANCE';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get appearanceHint =>
      'Choose how My Train looks. \"System\" follows your device setting automatically.';

  @override
  String get sectionLanguage => 'LANGUAGE';

  @override
  String get language => 'Language';

  @override
  String get sectionAbout => 'ABOUT';

  @override
  String aboutVersion(Object version) {
    return 'Version $version';
  }

  @override
  String get aboutCoverage => 'Coverage';

  @override
  String aboutCoverageValue(Object count) {
    return '$count railway stations';
  }

  @override
  String get aboutStationData => 'Station data';

  @override
  String get chooseLanguage => 'Choose a language';

  @override
  String get chooseLanguageSubtitle => 'Pick how you\'d like to read My Train.';

  @override
  String get submit => 'Submit';

  @override
  String languageChanged(Object language) {
    return 'Language set to $language';
  }

  @override
  String platformNumber(Object platform) {
    return 'Platform $platform';
  }

  @override
  String get weekdayLetters => 'S,M,T,W,Th,F,Sa';

  @override
  String get weekdayLettersCompact => 'S,M,T,W,T,F,S';

  @override
  String runsUntil(Object date) {
    return 'Runs till $date';
  }
}
