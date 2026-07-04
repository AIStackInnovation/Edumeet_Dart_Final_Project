import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';

/// Next-gen monthly lecture schedule planner for ERP dashboards.
class CalendarScheduler extends StatefulWidget {
  final List<Lecture> lectures;
  const CalendarScheduler({super.key, required this.lectures});

  @override
  State<CalendarScheduler> createState() => _CalendarSchedulerState();
}

class _CalendarSchedulerState extends State<CalendarScheduler> {
  late DateTime _selectedDay;
  late DateTime _currentMonth;

  @override
  void initState() {
    super.initState();
    _selectedDay = DateTime.now();
    _currentMonth = DateTime(DateTime.now().year, DateTime.now().month, 1);
  }

  List<Lecture> _getLecturesForDay(DateTime day) {
    return widget.lectures.where((l) {
      if (l.scheduledAt == null) return false;
      final sch = l.scheduledAt!.toLocal();
      return sch.year == day.year && sch.month == day.month && sch.day == day.day;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final firstDayOfMonth = DateTime(_currentMonth.year, _currentMonth.month, 1);
    final totalDaysInMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 0).day;
    final startWeekday = firstDayOfMonth.weekday; // 1 = Mon, 7 = Sun

    // Month name
    final monthNames = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];
    final monthString = '${monthNames[_currentMonth.month - 1]} ${_currentMonth.year}';

    // Day grid items
    final List<Widget> dayWidgets = [];

    // Weekday headers (M, T, W...)
    final weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    for (final day in weekdays) {
      dayWidgets.add(
        Center(
          child: Text(
            day,
            style: GoogleFonts.poppins(
              fontWeight: FontWeight.w800,
              fontSize: 12,
              color: isDark ? const Color(0xFF64748B) : AppColors.ink400,
            ),
          ),
        ),
      );
    }

    // Blank spaces for offset
    final leadingBlanks = startWeekday - 1;
    for (int i = 0; i < leadingBlanks; i++) {
      dayWidgets.add(const SizedBox.shrink());
    }

    // Actual calendar days
    for (int day = 1; day <= totalDaysInMonth; day++) {
      final date = DateTime(_currentMonth.year, _currentMonth.month, day);
      final isSelected = date.year == _selectedDay.year &&
          date.month == _selectedDay.month &&
          date.day == _selectedDay.day;
      final isToday = date.year == DateTime.now().year &&
          date.month == DateTime.now().month &&
          date.day == DateTime.now().day;
      
      final dayLectures = _getLecturesForDay(date);
      final hasEvents = dayLectures.isNotEmpty;

      dayWidgets.add(
        GestureDetector(
          onTap: () => setState(() => _selectedDay = date),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFF6366F1)
                  : (isToday
                      ? const Color(0xFF6366F1).withOpacity(0.15)
                      : Colors.transparent),
              shape: BoxShape.circle,
              border: isToday && !isSelected
                  ? Border.all(color: const Color(0xFF6366F1), width: 1.5)
                  : null,
            ),
            alignment: Alignment.center,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Text(
                  day.toString(),
                  style: GoogleFonts.poppins(
                    fontWeight: isSelected || isToday ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 13,
                    color: isSelected
                        ? Colors.white
                        : (isToday
                            ? const Color(0xFF6366F1)
                            : (isDark ? Colors.white70 : AppColors.textPrimary)),
                  ),
                ),
                if (hasEvents && !isSelected)
                  Positioned(
                    bottom: 4,
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: const BoxDecoration(
                        color: Color(0xFF00D4FF),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    final selectedLectures = _getLecturesForDay(_selectedDay);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Calendar header with controls
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              monthString,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
            Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded, size: 20),
                  onPressed: () {
                    setState(() {
                      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month - 1, 1);
                    });
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right_rounded, size: 20),
                  onPressed: () {
                    setState(() {
                      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 1);
                    });
                  },
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Calendar grid layout
        GridView.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1,
          ),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: dayWidgets.length,
          itemBuilder: (context, index) => dayWidgets[index],
        ),
        const SizedBox(height: 24),
        Divider(color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0)),
        const SizedBox(height: 14),

        // Events list for the selected day
        Text(
          'Events on ${_selectedDay.day}/${_selectedDay.month}',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 14,
            color: isDark ? Colors.white : AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        if (selectedLectures.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'No live classes or sessions scheduled.',
              style: GoogleFonts.poppins(
                fontSize: 12.5,
                color: isDark ? const Color(0xFF64748B) : AppColors.ink500,
              ),
            ),
          )
        else
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: selectedLectures.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (ctx, idx) {
              final l = selectedLectures[idx];
              final sch = l.scheduledAt!.toLocal();
              final time = '${sch.hour.toString().padLeft(2, '0')}:${sch.minute.toString().padLeft(2, '0')}';
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E243A) : const Color(0xFFF8FAFF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isDark ? const Color(0xFF2A2F45) : const Color(0xFFE2E8F0),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF6366F1).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        time,
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: const Color(0xFF6366F1),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                              color: isDark ? Colors.white : AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            lectureTypeToUiString(l.type),
                            style: GoogleFonts.poppins(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF00D4FF),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
