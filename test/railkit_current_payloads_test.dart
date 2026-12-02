import 'package:flutter_test/flutter_test.dart';
import 'package:my_train/data/railkit_mappers.dart';
import 'package:my_train/models/rail_station.dart';

void main() {
  const from = RailStation(code: 'NDLS', name: 'New Delhi');
  const to = RailStation(code: 'BCT', name: 'Mumbai Central');

  test('current train-search rows map into real result cards', () {
    final rows = trainsFromRailkitSearch(
      [
        {
          'train_no': '55555',
          'train_name': 'TEST EXPRESS',
          'from_stn_name': 'New Delhi',
          'from_stn_code': 'NDLS',
          'to_stn_name': 'Mumbai Central',
          'to_stn_code': 'BCT',
          'from_time': '06:15',
          'to_time': '22:30',
          'travel_time': '16:15 hrs',
          'running_days': '1010101',
        },
      ],
      from,
      to,
    );

    expect(rows, hasLength(1));
    expect(rows.single.number, '55555');
    expect(rows.single.name, 'TEST EXPRESS');
    expect(rows.single.departure, '06:15');
    expect(rows.single.arrival, '22:30');
    expect(rows.single.duration, '16h 15m');
    expect(rows.single.runningDaysMask, '1010101');
  });

  test('current station-live payload uses nested arrival data', () {
    final rows = stationBoardFromRailkit({
      'summary': '1 train',
      'totalTrains': 1,
      'trains': [
        {
          'trainNo': '55555',
          'trainName': 'TEST EXPRESS',
          'sourceName': 'New Delhi',
          'destName': 'Mumbai Central',
          'platform': '4',
          'status': 'ARRIVING',
          'arrival': {
            'scheduled': '10:00',
            'actual': '10:05',
            'delay': '5 Min',
          },
          'departure': {
            'scheduled': '10:20',
            'actual': '10:22',
            'delay': '2 Min',
          },
        },
      ],
    });

    expect(rows, hasLength(1));
    expect(rows.single.trainNumber, '55555');
    expect(rows.single.origin, 'New Delhi');
    expect(rows.single.destination, 'Mumbai Central');
    expect(rows.single.scheduledTime, '10:00');
    expect(rows.single.expectedTime, '10:05');
    expect(rows.single.delayMinutes, 5);
    expect(rows.single.platform, '4');
  });

  test('current flat fare payload maps to one requested-class row', () {
    final fare = fareFromRailkit(
      {
        'trainNo': '55555',
        'trainName': 'TEST EXPRESS',
        'from': 'NDLS',
        'to': 'BCT',
        'distance': 1384,
        'travelClass': '3A',
        'baseFare': 1200,
        'reservationCharge': 40,
        'superfastCharge': 45,
        'gst': 64,
        'totalFare': 1349,
      },
      'NDLS',
      'BCT',
      '55555',
    );

    expect(fare, isNotNull);
    expect(fare!.fares, hasLength(1));
    expect(fare.fares.single.classCode, '3A');
    expect(fare.fares.single.baseFare, 1200);
    expect(fare.fares.single.totalFare, 1349);
  });

  test('current train-history payload maps nested station timings', () {
    final history = trainHistoryFromRailkit(
      {
        'trainNo': '55555',
        'trainName': 'TEST EXPRESS',
        'journeyDate': '23-10-2026',
        'statusText': 'Completed',
        'stations': [
          {
            'stationCode': 'NDLS',
            'stationName': 'New Delhi',
            'arrival': {'scheduled': '06:00', 'actual': '06:03', 'delay': 3},
            'departure': {'scheduled': '06:15', 'actual': '06:18', 'delay': 3},
          },
        ],
      },
      '55555',
      '2026-10-23',
    );

    expect(history, isNotNull);
    expect(history!.statusNote, 'Completed');
    expect(history.stops, hasLength(1));
    expect(history.stops.single.stationCode, 'NDLS');
    expect(history.stops.single.scheduledArrival, '06:00');
    expect(history.stops.single.actualArrival, '06:03');
    expect(history.stops.single.delayMinutes, 3);
  });

  test('current cancelled-trains groups preserve full and partial status', () {
    final trains = cancelledTrainsFromRailkit({
      'fullyCancelledTrains': [
        {
          'trainNo': '55555',
          'trainName': 'TEST EXPRESS',
          'source': {'code': 'NDLS', 'name': 'New Delhi'},
          'destination': {'code': 'BCT', 'name': 'Mumbai Central'},
          'date': '24-10-2026',
        },
      ],
      'partiallyCancelledTrains': [
        {
          'trainNo': '55556',
          'trainName': 'TEST RETURN',
          'cancelledSegment': {
            'from': {'code': 'BCT', 'name': 'Mumbai Central'},
            'to': {'code': 'NDLS', 'name': 'New Delhi'},
          },
          'startDate': '24-10-2026',
          'endDate': '25-10-2026',
        },
      ],
    });

    expect(trains, hasLength(2));
    expect(trains[0].isFullyCancelled, isTrue);
    expect(trains[0].origin, 'New Delhi');
    expect(trains[0].destination, 'Mumbai Central');
    expect(trains[1].isFullyCancelled, isFalse);
    expect(trains[1].origin, 'Mumbai Central');
    expect(trains[1].destination, 'New Delhi');
  });
}
