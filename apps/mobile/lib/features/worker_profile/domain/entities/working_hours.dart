enum Weekday { mon, tue, wed, thu, fri, sat, sun }

/// Minutes since midnight, for example 540 for 09:00.
typedef DayMinutes = int;

/// The working days and one time for all of them. A single time is quicker to
/// enter and enough for local work.
class WorkingHours {
  const WorkingHours({
    this.days = const <Weekday>{
      Weekday.mon,
      Weekday.tue,
      Weekday.wed,
      Weekday.thu,
      Weekday.fri,
      Weekday.sat,
    },
    this.from = 9 * 60,
    this.to = 19 * 60,
  });

  final Set<Weekday> days;
  final DayMinutes from;
  final DayMinutes to;

  bool get isValid => days.isNotEmpty && from < to;

  WorkingHours copyWith({
    Set<Weekday>? days,
    DayMinutes? from,
    DayMinutes? to,
  }) => WorkingHours(
    days: days ?? this.days,
    from: from ?? this.from,
    to: to ?? this.to,
  );
}
