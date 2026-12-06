/// Time-of-day phases shared by every scene (and the run background).
enum DayPhase { sunrise, day, sunset, night }

/// 06-08 sunrise, 08-19 day, 19-21 sunset, 21-06 night.
DayPhase phaseAt(int hour) {
  if (hour >= 6 && hour < 8) return DayPhase.sunrise;
  if (hour >= 8 && hour < 19) return DayPhase.day;
  if (hour >= 19 && hour < 21) return DayPhase.sunset;
  return DayPhase.night;
}
