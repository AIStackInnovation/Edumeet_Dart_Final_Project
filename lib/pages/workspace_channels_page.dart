import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:chewie/chewie.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:socket_io_client/socket_io_client.dart' as io;
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'file_viewer_page.dart';

import '../utils/transliteration.dart';
import '../models/chat_models.dart';
import '../models/models.dart';
import '../services/auth_provider.dart';
import '../services/chat_api.dart';
import '../services/cloudinary_upload.dart';
import '../services/courses_api.dart';
import '../services/socket_service.dart';
import '../services/upload_limits.dart';
import '../services/user_api.dart';
import '../theme/app_theme.dart';
import '../widgets/attach_bottom_sheet.dart';
import '../widgets/aurora_background.dart';
import '../widgets/avatar.dart';
import '../widgets/badge.dart';
import '../widgets/glass_card.dart';
import '../widgets/navbar.dart';
import '../widgets/spinner.dart';
import '../widgets/toast.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/sound_service.dart';

/// Direct 1-to-1 Chat — student ↔ teacher per course (replaces public Q&A).
class WorkspaceChannelsPage extends StatefulWidget {
  final String? initialCourseId;
  final String? initialConversationId;
  final bool chatOnly;
  const WorkspaceChannelsPage({
    super.key,
    this.initialCourseId,
    this.initialConversationId,
    this.chatOnly = false,
  });

  @override
  State<WorkspaceChannelsPage> createState() => _WorkspaceChannelsPageState();
}

class _WorkspaceChannelsPageState extends State<WorkspaceChannelsPage> {
  bool _loading = true;
  List<Course> _myCourses = [];
  Course? _selectedCourse;
  bool _studentCoursePicked = false;
  Map<String, Conversation> _studentConversations = {};
  bool _isTeacher = false;
  User? _currentUser;

  // Teacher: list of conversations
  List<Conversation> _conversations = [];
  bool _loadingConvs = false;

  // Active socket reference
  io.Socket? _socket;

  // Active conversation (both roles)
  Conversation? _activeConv;
  List<ChatMessage> _messages = [];
  bool _loadingMessages = false;
  bool _hasMoreMessages = false;
  int _currentPage = 1;
  final ScrollController _scrollCtrl = ScrollController();

  // Composer
  final TextEditingController _msgCtrl = TextEditingController();
  bool _sending = false;
  bool _uploadingAttachment = false;
  double _uploadProgress = 0.0;
  int _uploadTotalBytes = 0;
  int _uploadedBytes = 0;
  String? _pendingAttachmentUrl;
  String? _pendingAttachmentType;
  String? _pendingAttachmentName;

  // advanced chat features state
  final Set<String> _failedMessageIds = {};
  ChatMessage? _replyToMessage;
  bool _isRecipientTyping = false;
  bool _isTypingLocal = false;
  int _initialUnreadCount = 0;

  // Speech to Text state
  final SpeechToText _speechToText = SpeechToText();
  bool _speechEnabled = false;
  bool _isListening = false;
  String _selectedSpeechLocale = 'en_IN'; // Default to English on first install
  bool _typeInEnglishLetters = true; // Toggle for transliteration (default ON)

  // BUG-B FIX: track intentional user stop so post-stop Android errors are ignored.
  // State machine: idle → listening → stopping → idle.
  // Never call listen() while stopping is in flight.
  bool _userStoppedIntentionally = false;
  DateTime? _lastStopTime;
  DateTime? _lastTapTime; // 300ms double-tap debounce

  // ValueNotifier for dictation partials — only the TextField rebuilds, not
  // the entire message list.
  final ValueNotifier<String> _dictationNotifier = ValueNotifier<String>('');

  // Sound level notifier — drives mic amplitude animation without setState.
  // Connects the onSoundLevelChange callback directly to the icon's AnimatedScale
  // so no part of the screen outside the mic icon rebuilds during dictation.
  final ValueNotifier<double> _soundLevelNotifier = ValueNotifier<double>(0.0);

  // GlobalKey attached to the mic GestureDetector so _showLanguagePicker() can
  // compute a RelativeRect anchored precisely above the mic icon.
  final GlobalKey _micButtonKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _init();
    _initSpeech();
    _scrollCtrl.addListener(_onScroll);
    _setupGlobalSocketListeners();
  }

  void _initSpeech() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedLocale = prefs.getString('selected_speech_locale');
      if (savedLocale != null && mounted) {
        setState(() {
          _selectedSpeechLocale = savedLocale;
        });
      }
      _typeInEnglishLetters = prefs.getBool('type_in_english_letters') ?? true;

      final available = await _speechToText.initialize(
        onError: (val) {
          // BUG-B FIX: Post-stop Android errors (error_client, error_speech_timeout,
          // error_no_match, error_audio) fire AFTER a manual stop. These are benign.
          // Suppress them completely if we stopped intentionally within the last 1.5s.
          final recentStop = _lastStopTime != null &&
              DateTime.now().difference(_lastStopTime!).inMilliseconds < 1500;
          if (_userStoppedIntentionally || recentStop) {
            if (kDebugMode) debugPrint('STT: suppressed post-stop error: $val');
            return;
          }

          final errorCode = val.errorMsg;

          // error_no_match / error_speech_timeout after idle: silent, just reset state
          if (errorCode == 'error_no_match' || errorCode == 'error_speech_timeout') {
            if (mounted) setState(() => _isListening = false);
            return;
          }

          // error_busy: retry once after 300ms (another app may have released the mic)
          if (errorCode == 'error_busy') {
            if (mounted) setState(() => _isListening = false);
            Future.delayed(const Duration(milliseconds: 300), () {
              if (mounted && !_isListening) _startListening();
            });
            return;
          }

          // Real errors (permission denied, recognizer unavailable): one clear message
          if (kDebugMode) debugPrint('STT error: $val (code: $errorCode)');
          if (mounted) {
            setState(() => _isListening = false);
            // Only surface genuinely user-actionable errors
            if (errorCode == 'error_permission') {
              toast.error('Microphone permission denied');
            } else if (errorCode == 'error_recognizer_busy' ||
                errorCode == 'error_server' ||
                errorCode == 'error_network') {
              toast.error('Voice recognition unavailable. Try again.');
            }
            // All other codes: silent reset
          }
        },
        onStatus: (val) {
          if (kDebugMode) debugPrint('STT status: $val');
          if (val == 'done' || val == 'notListening') {
            if (mounted) setState(() => _isListening = false);
          }
        },
      );
      if (mounted) {
        setState(() => _speechEnabled = available);
        if (!available) {
          if (kDebugMode) {
            debugPrint('STT: not available — may require voice recognition app');
          }
        }
      }

      // BUG-C FIX: check that en_IN is available; show hint if not
      if (available) {
        final locales = await _speechToText.locales();
        final hasEnIN = locales.any((l) => l.localeId.contains('en_IN') || l.localeId.contains('en-IN'));
        if (!hasEnIN && mounted) {
          if (kDebugMode) debugPrint('STT: en_IN not found in device locales: ${locales.map((l) => l.localeId).toList()}');
          // One-time hint — shown once per install
          final prefs2 = await SharedPreferences.getInstance();
          if (!(prefs2.getBool('stt_en_IN_hint_shown') ?? false)) {
            await prefs2.setBool('stt_en_IN_hint_shown', true);
            if (mounted) {
              toast.info('For best English recognition, download "English (India)" in Google voice settings');
            }
          }
        }
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Speech init failed: $e');
    }
  }

  void _startListening() {
    if (!_speechEnabled) {
      _initSpeech();
      return;
    }

    // BUG-B FIX: reset intentional-stop guard before new session
    _userStoppedIntentionally = false;

    // BUG-C FIX: clear any leftover partial-result buffer from the previous
    // session so stale text from a different language never prepends to new output.
    _dictationNotifier.value = '';

    // BUG-C FIX: always pass the current locale explicitly on every listen() call
    // (not just at initialize time). Indian-accent English degrades badly on en_US.
    if (kDebugMode) {
      debugPrint('STT: starting listen() with localeId=$_selectedSpeechLocale');
    }

    // Determine offline support
    _speechToText.locales().then((locs) {
      final hasLocale = locs.any((l) => l.localeId == _selectedSpeechLocale);
      if (hasLocale && kDebugMode) {
        debugPrint('STT: locale $_selectedSpeechLocale is available on device');
      }
    }).catchError((_) {});

    // Flip to listening state IMMEDIATELY before listen() resolves so the mic
    // turns red < 200 ms from tap (perceived-speed fix).
    setState(() => _isListening = true);

    String preDictationText = _msgCtrl.text; // Preserve pre-existing content

    _speechToText.listen(
      onResult: (result) {
        final speechText = result.recognizedWords;
        
        if (!result.finalResult) {
          // While speaking: write partial results directly
          _dictationNotifier.value = speechText;
          _msgCtrl.text = preDictationText.isEmpty ? speechText : '$preDictationText $speechText';
          _msgCtrl.selection = TextSelection.fromPosition(
            TextPosition(offset: _msgCtrl.text.length),
          );
        } else {
          // Dictation finalized: run confidence gate & transliteration logic
          final confidence = result.confidence;
          if (kDebugMode) {
            debugPrint('STT: final result received. locale=$_selectedSpeechLocale, confidence=$confidence, raw="$speechText"');
          }

          // Confidence gate: apply only when confidence > 0 and < 0.3
          if (confidence > 0.0 && confidence < 0.3) {
            if (kDebugMode) debugPrint('STT: Ignored final result due to low confidence ($confidence): $speechText');
            toast.info('Couldn\'t hear clearly — speak closer to the phone');
            // Revert back to original message body
            _dictationNotifier.value = '';
            _msgCtrl.text = preDictationText;
            return;
          }

          // If language is Hindi/Marathi and Type in English letters toggle is active
          final isLangEligible = _selectedSpeechLocale == 'hi_IN' || _selectedSpeechLocale == 'mr_IN';
          if (isLangEligible && _typeInEnglishLetters) {
            // 1. Show Devanagari first
            _dictationNotifier.value = speechText;
            _msgCtrl.text = preDictationText.isEmpty ? speechText : '$preDictationText $speechText';
            
            // 2. Transliterate after 500ms delay
            Future.delayed(const Duration(milliseconds: 500), () {
              if (!mounted) return;
              final transliterated = Transliterator.transliteratePhrase(speechText);
              if (kDebugMode) {
                debugPrint('STT: transliterated raw="$speechText" to final="$transliterated"');
              }
              _dictationNotifier.value = transliterated;
              _msgCtrl.text = preDictationText.isEmpty ? transliterated : '$preDictationText $transliterated';
              _msgCtrl.selection = TextSelection.fromPosition(
                TextPosition(offset: _msgCtrl.text.length),
              );
            });
          } else {
            // Keep normal output
            _dictationNotifier.value = speechText;
            _msgCtrl.text = preDictationText.isEmpty ? speechText : '$preDictationText $speechText';
            _msgCtrl.selection = TextSelection.fromPosition(
              TextPosition(offset: _msgCtrl.text.length),
            );
          }
        }
      },
      // Wire sound level directly to a ValueNotifier — no setState, so only
      // the mic icon AnimatedScale rebuilds (~50 ms cadence).
      onSoundLevelChange: (level) => _soundLevelNotifier.value = level,
      listenOptions: SpeechListenOptions(
        partialResults: true,
        listenMode: ListenMode.dictation,
        cancelOnError: false, // BUG-B FIX: don't auto-cancel on minor errors
        localeId: _selectedSpeechLocale,
        listenFor: const Duration(seconds: 90),
        pauseFor: const Duration(seconds: 4),
      ),
    );
  }

  void _stopListening() async {
    // BUG-B FIX: mark as intentional stop BEFORE calling stop() so any
    // Android error callbacks that fire within 1.5s after stop() are suppressed.
    _userStoppedIntentionally = true;
    _lastStopTime = DateTime.now();

    await _speechToText.stop(); // stop (not cancel) preserves the final result
    _soundLevelNotifier.value = 0.0; // collapse amplitude animation immediately
    if (mounted) setState(() => _isListening = false);

    // Reset the flag after the benign-error window has closed
    Future.delayed(const Duration(milliseconds: 1500), () {
      _userStoppedIntentionally = false;
    });
  }

  String _getLanguageShortCode() {
    switch (_selectedSpeechLocale) {
      case 'en_IN':
        return 'EN';
      case 'hi_IN':
        return 'हि';
      case 'mr_IN':
        return 'म';
      default:
        return 'EN';
    }
  }

  void _handleMicTap() {
    final now = DateTime.now();
    if (_lastTapTime != null && now.difference(_lastTapTime!).inMilliseconds < 300) {
      if (kDebugMode) debugPrint('STT: debounced rapid tap');
      return;
    }
    _lastTapTime = now;

    // Use current in-memory locale selection to eliminate async SharedPreferences loading lag.
    if (_isListening) {
      _stopListening();
    } else {
      _startListening();
    }
  }

  /// Shows the language selector bottom sheet.
  /// Invoked on long-press (or first-ever tap).
  Future<void> _showLanguagePicker() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF1E243A) : Colors.white;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Widget buildTile(String label, String englishLabel, String locale) {
              final isSelected = _selectedSpeechLocale == locale;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Material(
                  color: isSelected
                      ? const Color(0xFF6366F1).withAlpha(35)
                      : (isDark ? const Color(0xFF2A2F45) : Colors.grey.shade100),
                  borderRadius: BorderRadius.circular(12),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () {
                      // BUG-C FIX: if a session is active when the user switches language,
                      // stop it first so the new locale is applied cleanly on the next listen().
                      if (_isListening) {
                        _stopListening();
                      }
                      setState(() {
                        _selectedSpeechLocale = locale;
                      });
                      SharedPreferences.getInstance().then((prefs) {
                        prefs.setString('selected_speech_locale', locale);
                      });
                      Navigator.pop(ctx);
                      toast.success('Voice typing: $label');
                      _startListening();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 14.0),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  label,
                                  style: GoogleFonts.inter(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: isSelected
                                        ? const Color(0xFF6366F1)
                                        : (isDark ? Colors.white : AppColors.textPrimary),
                                  ),
                                ),
                                if (englishLabel.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    englishLabel,
                                    style: GoogleFonts.inter(
                                      fontSize: 11.5,
                                      color: isSelected
                                          ? const Color(0xFF6366F1).withAlpha(180)
                                          : Colors.grey,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (isSelected)
                            const Icon(
                              Icons.check_circle_rounded,
                              color: Color(0xFF6366F1),
                              size: 20,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }

            return Container(
              decoration: BoxDecoration(
                color: bg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : Colors.black12,
                        borderRadius: BorderRadius.circular(2.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Voice typing language',
                    style: GoogleFonts.inter(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  buildTile('English', 'English (India)', 'en_IN'),
                  buildTile('हिंदी', 'Hindi', 'hi_IN'),
                  buildTile('मराठी', 'Marathi', 'mr_IN'),
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Type in English letters',
                            style: GoogleFonts.inter(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'Transliterates Hindi/Marathi voice input',
                            style: GoogleFonts.inter(
                              fontSize: 11.5,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                      Switch(
                        value: _typeInEnglishLetters,
                        activeColor: const Color(0xFF6366F1),
                        onChanged: (val) {
                          setSheetState(() {
                            _typeInEnglishLetters = val;
                          });
                          setState(() {});
                          SharedPreferences.getInstance().then((prefs) {
                            prefs.setBool('type_in_english_letters', val);
                          });
                        },
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _leaveSocketRoom();
    _cleanupGlobalSocketListeners();
    _scrollCtrl.dispose();
    _msgCtrl.dispose();
    _dictationNotifier.dispose();
    _soundLevelNotifier.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final auth = context.read<AuthProvider>();
    _currentUser = auth.user;
    _isTeacher = auth.user?.role == Role.teacher;
    try {
      final courses = _isTeacher
          ? await CoursesApi.mineTeaching()
          : (await EnrollmentsApi.library())
              .where((e) => !e.isExpired)
              .map((e) => e.course)
              .toList();
      if (mounted) {
        Course? targetCourse;
        if (widget.initialCourseId != null) {
          try {
            targetCourse = courses.firstWhere((c) => c.id == widget.initialCourseId);
          } catch (_) {
            if (courses.isNotEmpty) targetCourse = courses.first;
          }
        } else if (courses.isNotEmpty) {
          targetCourse = courses.first;
        }

        setState(() {
          _myCourses = courses;
          _loading = false;
          _studentCoursePicked = _isTeacher || courses.length == 1 || widget.chatOnly;
        });

        if (targetCourse != null) {
          _onCourseSelected(targetCourse);
        }

        if (!_isTeacher) {
          final Map<String, Conversation> studentConvs = {};
          for (final c in courses) {
            try {
              final conv = await ChatApi.getMyConversation(c.id);
              studentConvs[c.id] = conv;
            } catch (_) {}
          }
          if (mounted) {
            setState(() {
              _studentConversations = studentConvs;
            });
          }
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        toast.error('Failed to load courses: $e');
      }
    }
  }

  void _onCourseSelected(Course course) {
    _leaveSocketRoom();
    setState(() {
      _selectedCourse = course;
      _conversations = [];
      _activeConv = null;
      _messages = [];
    });
    if (_isTeacher) {
      _loadConversations();
    } else {
      _loadStudentConversation();
    }
  }

  Future<void> _loadConversations({String? search}) async {
    if (!mounted || _selectedCourse == null) return;
    setState(() => _loadingConvs = true);
    try {
      final convs =
          await ChatApi.listConversations(_selectedCourse!.id, search: search);
      if (mounted) {
        Conversation? targetConv;
        if (widget.initialConversationId != null && search == null) {
          try {
            targetConv = convs.firstWhere((c) => c.id == widget.initialConversationId);
          } catch (_) {}
        }
        setState(() {
          _conversations = convs;
          _loadingConvs = false;
          if (targetConv != null) {
            _openConversation(targetConv);
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingConvs = false);
        toast.error('Failed to load conversations: $e');
      }
    }
  }

  Future<void> _loadStudentConversation() async {
    if (!mounted || _selectedCourse == null) return;
    setState(() => _loadingMessages = true);
    try {
      final conv = await ChatApi.getMyConversation(_selectedCourse!.id);
      if (mounted) {
        setState(() => _activeConv = conv);
        await _openConversation(conv);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingMessages = false);
        toast.error('Failed to load chat: $e');
      }
    }
  }

  Future<void> _openConversation(Conversation conv) async {
    _leaveSocketRoom();
    setState(() {
      _activeConv = conv;
      _messages = [];
      _currentPage = 1;
      _hasMoreMessages = false;
      _loadingMessages = true;
      _initialUnreadCount = _isTeacher ? conv.teacherUnread : conv.studentUnread;
      _replyToMessage = null;
      _isRecipientTyping = false;
      _isTypingLocal = false;
    });
    _joinSocketRoom(conv.id);
    try {
      final result = await ChatApi.getMessages(conv.id, page: 1);
      if (mounted) {
        setState(() {
          _messages = List<ChatMessage>.from(result['messages']);
          _hasMoreMessages = result['hasMore'] == true;
          _loadingMessages = false;
        });
        await ChatApi.markRead(conv.id);
        WidgetsBinding.instance
            .addPostFrameCallback((_) => _scrollToBottom());
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loadingMessages = false);
        toast.error('Failed to load messages: $e');
      }
    }
  }

  void _joinSocketRoom(String convId) {
    _socket = getSocket();
    _socket?.emit('chat:join', convId);
  }

  void _leaveSocketRoom() {
    if (_activeConv != null) {
      _socket?.emit('chat:leave', _activeConv!.id);
    }
  }

  void _setupGlobalSocketListeners() {
    _socket = getSocket();
    _socket?.emit('course:refresh-rooms');
    
    _socket?.on('connect', (_) {
      _socket?.emit('course:refresh-rooms');
      _silentRefetch();
    });
    _socket?.on('reconnect', (_) {
      _socket?.emit('course:refresh-rooms');
      _silentRefetch();
    });
    
    _socket?.on('chat:new-message', (data) {
      final msg = ChatMessage.fromJson(Map<String, dynamic>.from(data));
      if (!mounted) return;
      if (msg.senderId != _currentUser?.id) {
        SoundService.playNotification();
      }
      
      // 1. If we are currently in this active conversation, update the messages list
      if (_activeConv != null && _activeConv!.id == msg.conversationId) {
        if (!_messages.any((m) => m.id == msg.id)) {
          setState(() {
            if (msg.senderId == _currentUser?.id) {
              final tempIdx = _messages.indexWhere((m) => m.id.startsWith('temp_') && m.text == msg.text && m.attachmentUrl == msg.attachmentUrl);
              if (tempIdx != -1) {
                _messages[tempIdx] = msg;
                return;
              }
            }
            _messages.add(msg);
          });
          ChatApi.markRead(msg.conversationId);
          WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
        }
      }
      
      // 2. Update conversation list for teacher or student list view
      final idx = _conversations.indexWhere((c) => c.id == msg.conversationId);
      if (idx != -1) {
        final existing = _conversations[idx];
        final isMsgFromMe = msg.senderId == _currentUser?.id;
        final updatedConv = Conversation(
          id: existing.id,
          courseId: existing.courseId,
          studentId: existing.studentId,
          teacherId: existing.teacherId,
          student: existing.student,
          teacher: existing.teacher,
          lastMessageAt: msg.createdAt,
          studentUnread: !isMsgFromMe && !_isTeacher && (_activeConv?.id != msg.conversationId)
              ? existing.studentUnread + 1
              : existing.studentUnread,
          teacherUnread: !isMsgFromMe && _isTeacher && (_activeConv?.id != msg.conversationId)
              ? existing.teacherUnread + 1
              : existing.teacherUnread,
          lastMessage: msg,
        );
        setState(() {
          _conversations[idx] = updatedConv;
          _conversations.sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
        });
      } else {
        if (_selectedCourse != null) {
          _loadConversations();
        }
      }
    });

    _socket?.on('chat:message-updated', (data) {
      final updated = ChatMessage.fromJson(Map<String, dynamic>.from(data));
      if (!mounted) return;
      if (_activeConv != null && _activeConv!.id == updated.conversationId) {
        setState(() {
          _messages = _messages.map((m) => m.id == updated.id ? updated : m).toList();
        });
      }
      final idx = _conversations.indexWhere((c) => c.id == updated.conversationId);
      if (idx != -1) {
        final existing = _conversations[idx];
        if (existing.lastMessage?.id == updated.id) {
          setState(() {
            _conversations[idx] = Conversation(
              id: existing.id,
              courseId: existing.courseId,
              studentId: existing.studentId,
              teacherId: existing.teacherId,
              student: existing.student,
              teacher: existing.teacher,
              lastMessageAt: existing.lastMessageAt,
              studentUnread: existing.studentUnread,
              teacherUnread: existing.teacherUnread,
              lastMessage: updated,
            );
          });
        }
      }
    });

    _socket?.on('chat:typing-start', (data) {
      if (data['conversationId'] == _activeConv?.id && data['userId'] != _currentUser?.id && mounted) {
        setState(() => _isRecipientTyping = true);
      }
    });

    _socket?.on('chat:typing-stop', (data) {
      if (data['conversationId'] == _activeConv?.id && data['userId'] != _currentUser?.id && mounted) {
        setState(() => _isRecipientTyping = false);
      }
    });

    _socket?.on('chat:read', (data) {
      final readUserId = data['userId']?.toString();
      final convId = data['conversationId']?.toString();
      if (!mounted) return;
      
      if (_activeConv != null && _activeConv!.id == convId && readUserId != _currentUser?.id) {
        setState(() {
          _messages = _messages.map((m) {
            if (m.senderId == _currentUser?.id && m.readAt == null) {
              return ChatMessage(
                id: m.id,
                conversationId: m.conversationId,
                senderId: m.senderId,
                sender: m.sender,
                text: m.text,
                attachmentUrl: m.attachmentUrl,
                attachmentType: m.attachmentType,
                attachmentName: m.attachmentName,
                createdAt: m.createdAt,
                readAt: DateTime.now(),
                replyToMessageId: m.replyToMessageId,
                replyToMessage: m.replyToMessage,
                forwardedFromMessageId: m.forwardedFromMessageId,
                deletedForEveryone: m.deletedForEveryone,
                deletedFor: m.deletedFor,
              );
            }
            return m;
          }).toList();
        });
      }
      
      final idx = _conversations.indexWhere((c) => c.id == convId);
      if (idx != -1) {
        final existing = _conversations[idx];
        setState(() {
          _conversations[idx] = Conversation(
            id: existing.id,
            courseId: existing.courseId,
            studentId: existing.studentId,
            teacherId: existing.teacherId,
            student: existing.student,
            teacher: existing.teacher,
            lastMessageAt: existing.lastMessageAt,
            studentUnread: readUserId == existing.studentId ? 0 : existing.studentUnread,
            teacherUnread: readUserId == existing.teacherId ? 0 : existing.teacherUnread,
            lastMessage: existing.lastMessage,
          );
        });
      }
    });

    _socket?.on('profile:updated', (data) {
      if (data is! Map) return;
      final userId = data['userId']?.toString();
      final name = data['name']?.toString() ?? '';
      final avatarUrl = data['avatarUrl']?.toString();
      if (!mounted || userId == null) return;

      if (avatarUrl != null && avatarUrl.isNotEmpty) {
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
      }

      setState(() {
        _conversations = _conversations.map((c) {
          var updatedStudent = c.student;
          var updatedTeacher = c.teacher;

          if (c.studentId == userId && c.student != null) {
            updatedStudent = ChatUser(
              id: c.student!.id,
              name: name,
              avatarColor: c.student!.avatarColor,
              avatarUrl: avatarUrl,
            );
          }
          if (c.teacherId == userId && c.teacher != null) {
            updatedTeacher = ChatUser(
              id: c.teacher!.id,
              name: name,
              avatarColor: c.teacher!.avatarColor,
              avatarUrl: avatarUrl,
            );
          }

          return Conversation(
            id: c.id,
            courseId: c.courseId,
            studentId: c.studentId,
            teacherId: c.teacherId,
            student: updatedStudent,
            teacher: updatedTeacher,
            lastMessageAt: c.lastMessageAt,
            studentUnread: c.studentUnread,
            teacherUnread: c.teacherUnread,
            lastMessage: c.lastMessage,
          );
        }).toList();

        if (_activeConv != null) {
          final c = _activeConv!;
          var updatedStudent = c.student;
          var updatedTeacher = c.teacher;

          if (c.studentId == userId && c.student != null) {
            updatedStudent = ChatUser(
              id: c.student!.id,
              name: name,
              avatarColor: c.student!.avatarColor,
              avatarUrl: avatarUrl,
            );
          }
          if (c.teacherId == userId && c.teacher != null) {
            updatedTeacher = ChatUser(
              id: c.teacher!.id,
              name: name,
              avatarColor: c.teacher!.avatarColor,
              avatarUrl: avatarUrl,
            );
          }

          _activeConv = Conversation(
            id: c.id,
            courseId: c.courseId,
            studentId: c.studentId,
            teacherId: c.teacherId,
            student: updatedStudent,
            teacher: updatedTeacher,
            lastMessageAt: c.lastMessageAt,
            studentUnread: c.studentUnread,
            teacherUnread: c.teacherUnread,
            lastMessage: c.lastMessage,
          );
        }
      });
    });
  }

  void _cleanupGlobalSocketListeners() {
    _socket?.off('connect');
    _socket?.off('reconnect');
    _socket?.off('chat:new-message');
    _socket?.off('chat:message-updated');
    _socket?.off('chat:typing-start');
    _socket?.off('chat:typing-stop');
    _socket?.off('chat:read');
    _socket?.off('profile:updated');
  }

  void _silentRefetch() {
    if (_selectedCourse != null && mounted) {
      if (_isTeacher) {
        _loadConversations();
      } else {
        _loadStudentConversation();
      }
    }
  }

  void _sendTypingEvent(bool typing) {
    if (_activeConv == null || _socket == null) return;
    _socket?.emit(typing ? 'chat:typing-start' : 'chat:typing-stop', {
      'conversationId': _activeConv!.id,
      'userId': _currentUser?.id,
    });
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels <= 80 &&
        _hasMoreMessages &&
        !_loadingMessages) {
      _loadMoreMessages();
    }
  }

  Future<void> _loadMoreMessages() async {
    if (!mounted || _activeConv == null) return;
    setState(() => _loadingMessages = true);
    final nextPage = _currentPage + 1;
    try {
      final result = await ChatApi.getMessages(_activeConv!.id, page: nextPage);
      if (mounted) {
        final older = List<ChatMessage>.from(result['messages']);
        setState(() {
          _messages = [...older, ..._messages];
          _currentPage = nextPage;
          _hasMoreMessages = result['hasMore'] == true;
          _loadingMessages = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingMessages = false);
    }
  }

  void _scrollToBottom() {
    if (_scrollCtrl.hasClients) {
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 200,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _pickAndUploadAttachment() async {
    if (!mounted) return;
    final picked = await AttachBottomSheet.show(context);
    if (picked == null) return;

    // Pre-upload size check with friendly message
    final cat = detectFileCategory(picked.filename);
    final limit = limitForCategory(cat);
    if (picked.fileSize > limit) {
      toast.error(fileTooLargeMessage(picked.fileSize));
      return;
    }

    setState(() {
      _uploadingAttachment = true;
      _uploadProgress = 0;
      _uploadTotalBytes = picked.fileSize;
      _uploadedBytes = 0;
    });

    try {
      final url = await uploadToCloudinaryUniversal(
        filePath: picked.filePath,
        bytes: picked.bytes != null
            ? Uint8List.fromList(picked.bytes!)
            : null,
        filename: picked.filename,
        onProgress: (p) => setState(() {
          _uploadProgress = p;
          _uploadedBytes = (p * _uploadTotalBytes).round();
        }),
      );

      final ext = picked.filename.split('.').last.toLowerCase();
      final String type;
      if (['jpg', 'jpeg', 'png', 'gif', 'webp', 'heic'].contains(ext)) {
        type = 'image';
      } else if (['mp4', 'mov', 'mkv', 'webm'].contains(ext)) {
        type = 'video';
      } else if (ext == 'pdf') {
        type = 'pdf';
      } else {
        type = 'file';
      }

      setState(() {
        _pendingAttachmentUrl = url;
        _pendingAttachmentType = type;
        _pendingAttachmentName = picked.filename;
        _uploadingAttachment = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _uploadingAttachment = false);
        toast.error(e.toString());
      }
    }
  }

  Future<void> _sendMessage() async {
    final text = _msgCtrl.text.trim();
    if ((text.isEmpty && _pendingAttachmentUrl == null) || _sending) return;
    
    _msgCtrl.clear();
    if (_isTypingLocal) {
      _isTypingLocal = false;
      _sendTypingEvent(false);
    }

    final tempId = 'temp_${DateTime.now().millisecondsSinceEpoch}';
    final tempMsg = ChatMessage(
      id: tempId,
      conversationId: _activeConv!.id,
      senderId: _currentUser!.id,
      text: text.isEmpty ? null : text,
      attachmentUrl: _pendingAttachmentUrl,
      attachmentType: _pendingAttachmentType,
      attachmentName: _pendingAttachmentName,
      createdAt: DateTime.now(),
      replyToMessageId: _replyToMessage?.id,
      replyToMessage: _replyToMessage,
    );

    setState(() {
      _messages.add(tempMsg);
      _replyToMessage = null;
      _pendingAttachmentUrl = null;
      _pendingAttachmentType = null;
      _pendingAttachmentName = null;
    });

    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());

    try {
      ChatMessage msg;
      if (tempMsg.attachmentUrl != null) {
        msg = await ChatApi.sendAttachmentMessage(
          _activeConv!.id,
          text: tempMsg.text,
          attachmentUrl: tempMsg.attachmentUrl!,
          attachmentType: tempMsg.attachmentType!,
          attachmentName: tempMsg.attachmentName!,
          replyToMessageId: tempMsg.replyToMessageId,
        );
      } else {
        msg = await ChatApi.sendTextMessage(
          _activeConv!.id,
          tempMsg.text ?? '',
          replyToMessageId: tempMsg.replyToMessageId,
        );
      }

      if (mounted) {
        setState(() {
          final idx = _messages.indexWhere((m) => m.id == tempId);
          if (idx != -1) {
            _messages[idx] = msg;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _failedMessageIds.add(tempId);
        });
        toast.error('Send failed. Tap message to retry.');
      }
    }
  }

  Future<void> _retrySendMessage(ChatMessage tempMsg) async {
    setState(() {
      _failedMessageIds.remove(tempMsg.id);
    });
    try {
      ChatMessage msg;
      if (tempMsg.attachmentUrl != null) {
        msg = await ChatApi.sendAttachmentMessage(
          _activeConv!.id,
          text: tempMsg.text,
          attachmentUrl: tempMsg.attachmentUrl!,
          attachmentType: tempMsg.attachmentType!,
          attachmentName: tempMsg.attachmentName!,
          replyToMessageId: tempMsg.replyToMessageId,
        );
      } else {
        msg = await ChatApi.sendTextMessage(
          _activeConv!.id,
          tempMsg.text ?? '',
          replyToMessageId: tempMsg.replyToMessageId,
        );
      }
      if (mounted) {
        setState(() {
          final idx = _messages.indexWhere((m) => m.id == tempMsg.id);
          if (idx != -1) {
            _messages[idx] = msg;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _failedMessageIds.add(tempMsg.id);
        });
        toast.error('Retry failed: $e');
      }
    }
  }

  // ── BUILD ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_activeConv != null) {
      return _buildChatScaffold();
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.surface,
        foregroundColor: isDark ? Colors.white : AppColors.textPrimary,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            if (Navigator.canPop(context)) {
              context.pop();
            } else {
              context.go('/home');
            }
          },
        ),
        title: Text(
          'Q&A',
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
      ),
      body: AuroraBackground(
        child: _loading
            ? const Center(child: Spinner())
            : _myCourses.isEmpty
                ? _buildEmptyState()
                : _buildBody(),
      ),
    );
  }

  Widget _buildEmptyState() => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.chat_bubble_outline_rounded,
                size: 72, color: AppColors.textSecondary),
            const SizedBox(height: 16),
            Text(
              _isTeacher
                  ? 'No courses yet.\nCreate a course to receive student messages.'
                  : 'Enroll in a course to chat with your teacher.',
              textAlign: TextAlign.center,
              style: GoogleFonts.inter(
                  color: AppColors.textSecondary, fontSize: 15),
            ),
          ],
        ),
      );

  Widget _buildBody() {
    if (!_isTeacher && _myCourses.length > 1 && !_studentCoursePicked) {
      return _buildStudentCoursePicker();
    }
    return Column(
      children: [
        if (_isTeacher)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: _myCourses.map((c) {
                final isSel = _selectedCourse?.id == c.id;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    selected: isSel,
                    label: Text(c.title),
                    selectedColor: AppColors.primary.withAlpha(40),
                    checkmarkColor: AppColors.primary,
                    labelStyle: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: isSel ? FontWeight.bold : FontWeight.normal,
                      color: isSel ? AppColors.primary : AppColors.secondaryTextOf(context),
                    ),
                    onSelected: (_) => _onCourseSelected(c),
                  ),
                );
              }).toList(),
            ),
          ),
        Expanded(child: _isTeacher ? _buildTeacherView() : _buildChatView()),
      ],
    );
  }

  Widget _buildStudentCoursePicker() {
    final recentDoubts = _studentConversations.values
        .where((conv) => conv.lastMessage != null)
        .toList();
    recentDoubts.sort((a, b) => b.lastMessageAt.compareTo(a.lastMessageAt));
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your Course Workspaces',
            style: GoogleFonts.inter(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _myCourses.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (ctx, idx) {
              final c = _myCourses[idx];
              final conv = _studentConversations[c.id];
              final unread = conv?.studentUnread ?? 0;
              final tColorHex = c.teacher?.avatarColor ?? '#6366F1';
              final teacherColor = Color(int.parse(tColorHex.replaceFirst('#', '0xFF')));

              return InkWell(
                onTap: () {
                  context.push('/workspace/chat?courseId=${c.id}');
                },
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: GlassCard(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: c.thumbnailUrl != null
                            ? CachedNetworkImage(
                                imageUrl: c.thumbnailUrl!,
                                width: 44,
                                height: 44,
                                fit: BoxFit.cover,
                              )
                            : Container(
                                width: 44,
                                height: 44,
                                color: AppColors.primary.withAlpha(20),
                                child: const Icon(Icons.school_rounded, color: AppColors.primary, size: 20),
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              c.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 8,
                                  backgroundColor: teacherColor,
                                  child: Text(
                                    (c.teacher?.name ?? '?')[0].toUpperCase(),
                                    style: const TextStyle(fontSize: 8, color: Colors.white, fontWeight: FontWeight.bold),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  c.teacher?.name ?? 'Teacher',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.secondaryTextOf(context),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (unread > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primary,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$unread',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                      const SizedBox(width: 8),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.secondaryTextOf(context),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          if (recentDoubts.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text(
              'Recent doubts',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: isDark ? Colors.white : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: recentDoubts.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (ctx, idx) {
                final conv = recentDoubts[idx];
                final course = _myCourses.firstWhere((c) => c.id == conv.courseId, orElse: () => _myCourses.first);
                final lastMsg = conv.lastMessage;
                final tColorHex = course.teacher?.avatarColor ?? '#6366F1';
                final teacherColor = Color(int.parse(tColorHex.replaceFirst('#', '0xFF')));

                return InkWell(
                  onTap: () {
                    setState(() {
                      _studentCoursePicked = true;
                    });
                    _onCourseSelected(course);
                  },
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: teacherColor,
                          child: Text(
                            (course.teacher?.name ?? '?')[0].toUpperCase(),
                            style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                course.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                              if (lastMsg != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  lastMsg.text ?? '📎 Attachment',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.secondaryTextOf(context),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _formatDate(conv.lastMessageAt),
                          style: TextStyle(
                            fontSize: 10.5,
                            color: AppColors.secondaryTextOf(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  // ── Teacher: conversation list ─────────────────────────────────────────────

  Widget _buildTeacherView() {
    if (_activeConv != null) return _buildChatView();
    return Column(children: [
      _buildSearchBar(),
      Expanded(
        child: _loadingConvs
            ? const Center(child: Spinner())
            : _conversations.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.inbox_rounded,
                            size: 56, color: AppColors.textSecondary),
                        const SizedBox(height: 12),
                        Text('No student messages yet',
                            style: GoogleFonts.inter(
                                color: AppColors.textSecondary, fontSize: 15)),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(12),
                    itemCount: _conversations.length,
                    itemBuilder: (_, i) => _buildConvTile(_conversations[i]),
                  ),
      ),
    ]);
  }

  Widget _buildSearchBar() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: TextField(
          decoration: InputDecoration(
            hintText: 'Search student...',
            prefixIcon: const Icon(Icons.search, color: AppColors.textSecondary),
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          ),
          style:
              GoogleFonts.inter(color: AppColors.textPrimary, fontSize: 14),
          onChanged: (v) =>
              _loadConversations(search: v.isEmpty ? null : v),
        ),
      );

  Widget _buildConvTile(Conversation conv) {
    final unread = conv.teacherUnread;
    final lastMsg = conv.lastMessage;
    final awaiting =
        lastMsg != null && lastMsg.senderId == conv.studentId;
    final color = Color(int.parse(
        conv.student?.avatarColor.replaceFirst('#', '0xFF') ??
            '0xFF6366f1'));

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        padding: const EdgeInsets.all(0),
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: color,
            child: Text(
              (conv.student?.name ?? '?')[0].toUpperCase(),
              style: GoogleFonts.inter(
                  color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          title: Row(children: [
            Expanded(
              child: Text(conv.student?.name ?? 'Student',
                  style: GoogleFonts.inter(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 14)),
            ),
            if (awaiting)
              AppBadge('Awaiting', tone: BadgeTone.warning),
          ]),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (lastMsg != null)
                Text(
                  lastMsg.text ??
                      '📎 ${lastMsg.attachmentName ?? "Attachment"}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(
                      color: AppColors.textSecondary, fontSize: 12),
                ),
              Text(
                _formatDate(conv.lastMessageAt),
                style: GoogleFonts.inter(
                    color: AppColors.textSecondary, fontSize: 11),
              ),
            ],
          ),
          trailing: unread > 0
              ? Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(10)),
                  child: Text('$unread',
                      style: GoogleFonts.inter(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold)),
                )
              : null,
          onTap: () {
            context.push('/workspace/chat?courseId=${_selectedCourse!.id}&conversationId=${conv.id}');
          },
        ),
      ),
    ).animate().fadeIn(duration: 200.ms);
  }

  // ── Chat View ──────────────────────────────────────────────────────────────

  void _showMiniProfile(String userId, String userName, String? avatarUrl, String avatarColorHex) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => _MiniProfileSheet(
        userId: userId,
        name: userName,
        avatarUrl: avatarUrl,
        avatarColorHex: avatarColorHex,
        isDark: isDark,
      ),
    );
  }

  Widget _buildChatScaffold() {
    final conv = _activeConv!;
    final String name = _isTeacher
        ? (conv.student?.name ?? 'Student')
        : (conv.teacher?.name ?? 'Teacher');
    final String avatarColorHex = _isTeacher
        ? (conv.student?.avatarColor ?? '#6366f1')
        : (conv.teacher?.avatarColor ?? '#6366f1');
    final String? avatarUrl = _isTeacher
        ? conv.student?.avatarUrl
        : conv.teacher?.avatarUrl;
    final String counterpartId = _isTeacher ? conv.studentId : conv.teacherId;
    final avatarColor = Color(int.parse(avatarColorHex.replaceFirst('#', '0xFF')));

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        _leaveSocketRoom();
        if (widget.chatOnly) {
          Navigator.pop(context);
          return;
        }
        if (_isTeacher) {
          setState(() {
            _activeConv = null;
            _messages = [];
          });
        } else {
          if (_myCourses.length > 1) {
            setState(() {
              _studentCoursePicked = false;
              _activeConv = null;
              _messages = [];
            });
          } else {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              context.go('/home');
            }
          }
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          elevation: 0.5,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded),
            onPressed: () {
              _leaveSocketRoom();
              if (widget.chatOnly) {
                Navigator.pop(context);
                return;
              }
              if (_isTeacher) {
                setState(() {
                  _activeConv = null;
                  _messages = [];
                });
              } else {
                if (_myCourses.length > 1) {
                  setState(() {
                    _studentCoursePicked = false;
                    _activeConv = null;
                    _messages = [];
                  });
                } else {
                  if (Navigator.canPop(context)) {
                    Navigator.pop(context);
                  } else {
                    context.go('/home');
                  }
                }
              }
            },
          ),
          title: GestureDetector(
            onTap: () => _showMiniProfile(counterpartId, name, avatarUrl, avatarColorHex),
            child: Row(
              children: [
                Avatar(
                  name: name,
                  avatarColor: avatarColorHex,
                  avatarUrl: avatarUrl,
                  size: 36,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        _isRecipientTyping ? 'typing...' : (_selectedCourse?.title ?? ''),
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: _isRecipientTyping ? AppColors.primary : AppColors.textSecondary,
                          fontWeight: _isRecipientTyping ? FontWeight.bold : FontWeight.normal,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        body: Column(
          children: [
            Expanded(child: _buildMessageList()),
            if (_replyToMessage != null) _buildReplyPreviewBar(),
            _buildComposer(),
          ],
        ),
      ),
    );
  }

  Widget _buildReplyPreviewBar() {
    if (_replyToMessage == null) return const SizedBox.shrink();
    final replySenderName = _replyToMessage!.senderId == _currentUser?.id ? 'You' : (_replyToMessage!.sender?.name ?? 'Other');
    final text = _replyToMessage!.deletedForEveryone ? 'This message was deleted' : (_replyToMessage!.text ?? '📎 Attachment');

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: Colors.grey.withAlpha(30))),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 36,
            color: AppColors.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Replying to $replySenderName',
                  style: GoogleFonts.inter(color: AppColors.primary, fontWeight: FontWeight.bold, fontSize: 11),
                ),
                Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.inter(color: AppColors.textSecondary, fontSize: 12),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 18),
            onPressed: () => setState(() => _replyToMessage = null),
          ),
        ],
      ),
    );
  }

  Widget _buildUnreadDivider() {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Expanded(child: Divider(color: AppColors.primary.withAlpha(80), thickness: 1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              '$_initialUnreadCount unread messages',
              style: GoogleFonts.inter(
                color: AppColors.primary,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(child: Divider(color: AppColors.primary.withAlpha(80), thickness: 1)),
        ],
      ),
    );
  }

  Widget _buildReplyQuoteBlock(ChatMessage msg, bool isMe) {
    final replyMsg = msg.replyToMessage!;
    final replySenderName = replyMsg.senderId == _currentUser?.id ? 'You' : (replyMsg.sender?.name ?? 'Other');
    final text = replyMsg.deletedForEveryone ? 'This message was deleted' : (replyMsg.text ?? '📎 Attachment');

    return GestureDetector(
      onTap: () {
        final idx = _messages.indexWhere((m) => m.id == replyMsg.id);
        if (idx != -1) {
          _scrollCtrl.animateTo(
            idx * 70.0,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
          );
        }
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: (isMe ? Colors.white : AppColors.background).withAlpha(40),
          borderRadius: BorderRadius.circular(6),
          border: Border(
            left: BorderSide(
              color: isMe ? Colors.white70 : AppColors.primary,
              width: 4,
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              replySenderName,
              style: GoogleFonts.inter(
                color: isMe ? Colors.white : AppColors.primary,
                fontWeight: FontWeight.bold,
                fontSize: 11,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                color: isMe ? Colors.white70 : AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMessageOptions(ChatMessage msg) {
    final isMyMsg = msg.senderId == _currentUser?.id;
    final isText = msg.text != null && msg.text!.isNotEmpty;

    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.reply_rounded),
                title: const Text('Reply'),
                onTap: () {
                  Navigator.pop(context);
                  setState(() {
                    _replyToMessage = msg;
                  });
                },
              ),
              if (isText && !msg.deletedForEveryone)
                ListTile(
                  leading: const Icon(Icons.copy_rounded),
                  title: const Text('Copy Text'),
                  onTap: () {
                    Navigator.pop(context);
                    Clipboard.setData(ClipboardData(text: msg.text ?? ''));
                    toast.success('Text copied to clipboard');
                  },
                ),
              if (_isTeacher && !msg.deletedForEveryone)
                ListTile(
                  leading: const Icon(Icons.share_rounded),
                  title: const Text('Forward Message'),
                  onTap: () {
                    Navigator.pop(context);
                    _showForwardDialog(msg);
                  },
                ),
              if (!msg.deletedForEveryone)
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                  title: const Text('Delete Message', style: TextStyle(color: Colors.red)),
                  onTap: () {
                    Navigator.pop(context);
                    _showDeleteDialog(msg, isMyMsg);
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  void _showForwardDialog(ChatMessage msg) {
    List<String> selectedIds = [];
    String searchQuery = '';
    
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDlgState) {
            final filtered = _conversations.where((c) {
              if (c.id == _activeConv?.id) return false;
              if (searchQuery.isEmpty) return true;
              final name = c.student?.name ?? '';
              return name.toLowerCase().contains(searchQuery.toLowerCase());
            }).toList();

            return AlertDialog(
              title: Text('Forward Message', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.bold)),
              content: SizedBox(
                width: double.maxFinite,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      decoration: const InputDecoration(
                        hintText: 'Search student...',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      ),
                      onChanged: (val) {
                        setDlgState(() {
                          searchQuery = val;
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    if (filtered.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 24),
                        child: Text('No students found'),
                      )
                    else
                      Flexible(
                        child: ListView.builder(
                          shrinkWrap: true,
                          itemCount: filtered.length,
                          itemBuilder: (context, idx) {
                            final conv = filtered[idx];
                            final studentName = conv.student?.name ?? 'Student';
                            final isSelected = selectedIds.contains(conv.id);

                            return CheckboxListTile(
                              title: Text(studentName, style: GoogleFonts.inter(fontSize: 13)),
                              value: isSelected,
                              onChanged: (checked) {
                                setDlgState(() {
                                  if (checked == true) {
                                    if (selectedIds.length >= 5) {
                                      toast.error('You can select up to 5 conversations');
                                      return;
                                    }
                                    selectedIds.add(conv.id);
                                  } else {
                                    selectedIds.remove(conv.id);
                                  }
                                });
                              },
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: selectedIds.isEmpty
                      ? null
                      : () async {
                          Navigator.pop(ctx);
                          toast.info('Forwarding...');
                          try {
                            await ChatApi.forwardMessage(msg.id, selectedIds);
                            toast.success('Message forwarded');
                          } catch (e) {
                            toast.error('Failed to forward: $e');
                          }
                        },
                  child: Text('Send (${selectedIds.length})'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDeleteDialog(ChatMessage msg, bool isMyMsg) {
    final showEveryone = isMyMsg && (DateTime.now().difference(msg.createdAt).inHours < 1);
    
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text('Delete Message?', style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.bold)),
          content: const Text('Are you sure you want to delete this message?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () async {
                Navigator.pop(ctx);
                try {
                  await ChatApi.deleteMessage(msg.id, type: 'me');
                  setState(() {
                    _messages.removeWhere((m) => m.id == msg.id);
                  });
                  toast.success('Deleted message');
                } catch (e) {
                  toast.error('Delete failed: $e');
                }
              },
              child: const Text('Delete for me', style: TextStyle(color: Colors.red)),
            ),
            if (showEveryone)
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(ctx);
                  try {
                    await ChatApi.deleteMessage(msg.id, type: 'everyone');
                    toast.success('Deleted for everyone');
                  } catch (e) {
                    toast.error('Delete failed: $e');
                  }
                },
                child: const Text('Delete for everyone'),
              ),
          ],
        );
      },
    );
  }

  Widget _buildChatView() {
    return Column(
      children: [
        Expanded(child: _buildMessageList()),
        if (_replyToMessage != null) _buildReplyPreviewBar(),
        _buildComposer(),
      ],
    );
  }

  Widget _buildMessageList() {
    if (_loadingMessages && _messages.isEmpty) {
      return const Center(child: Spinner());
    }
    if (_messages.isEmpty) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.chat_rounded,
              size: 56, color: AppColors.textSecondary),
          const SizedBox(height: 12),
          Text('No messages yet. Start the conversation!',
              style: GoogleFonts.inter(
                  color: AppColors.textSecondary, fontSize: 14)),
        ]),
      );
    }
    return ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      itemCount: _messages.length + (_loadingMessages ? 1 : 0),
      itemBuilder: (ctx, i) {
        if (_loadingMessages && i == 0) {
          return const Padding(
              padding: EdgeInsets.all(8),
              child: Center(child: Spinner(size: 20)));
        }
        final idx = _loadingMessages ? i - 1 : i;
        final msg = _messages[idx];
        return _buildBubble(msg, idx);
      },
    );
  }

  Widget _buildBubble(ChatMessage msg, int idx) {
    final isMe = msg.senderId == _currentUser?.id;
    final showDate = idx == 0 ||
        !_isSameDay(_messages[idx - 1].createdAt, msg.createdAt);
    final isDeleted = msg.deletedForEveryone;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Check if the sender is a teacher
    final isSenderTeacher = _activeConv != null && msg.senderId == _activeConv!.teacherId;

    // Bubbles layout alignment: Teacher left, Student right
    final alignment = isSenderTeacher ? Alignment.centerLeft : Alignment.centerRight;
    final crossAlign = isSenderTeacher ? CrossAxisAlignment.start : CrossAxisAlignment.end;

    // Bubble decoration
    final bubbleColor = isSenderTeacher
        ? (isDark ? AppColors.surfaceOf(context) : Colors.grey.shade100)
        : null; // null for gradient
    final textStyle = GoogleFonts.inter(
      color: isSenderTeacher ? AppColors.primaryTextOf(context) : Colors.white,
      fontSize: 13.5,
      fontStyle: isDeleted ? FontStyle.italic : FontStyle.normal,
    );

    return Column(
      crossAxisAlignment: crossAlign,
      children: [
        if (showDate) _buildDateSep(msg.createdAt),
        Dismissible(
          key: Key('reply_dismiss_${msg.id}'),
          direction: DismissDirection.startToEnd,
          confirmDismiss: (direction) async {
            if (!isDeleted) {
              setState(() {
                _replyToMessage = msg;
              });
            }
            return false;
          },
          background: Container(
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.only(left: 12),
            child: const Icon(Icons.reply_rounded, color: AppColors.primary, size: 20),
          ),
          child: GestureDetector(
            onLongPress: () => _showMessageOptions(msg),
            child: Align(
              alignment: alignment,
              child: Container(
                constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.72),
                margin: const EdgeInsets.symmetric(vertical: 3),
                decoration: BoxDecoration(
                  color: bubbleColor,
                  gradient: isSenderTeacher ? null : kBrandGradient,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(16),
                    topRight: const Radius.circular(16),
                    bottomLeft: Radius.circular(isSenderTeacher ? 4 : 16),
                    bottomRight: Radius.circular(isSenderTeacher ? 16 : 4),
                  ),
                  border: isSenderTeacher
                      ? Border.all(color: isDark ? const Color(0xFF2E334D) : const Color(0xFFE2E8F0))
                      : null,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isSenderTeacher && msg.sender != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: Text(msg.sender!.name,
                            style: GoogleFonts.inter(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                                fontSize: 10.5)),
                      ),
                    if (msg.forwardedFromMessageId != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.share_rounded, size: 10, color: Colors.grey),
                            const SizedBox(width: 4),
                            Text(
                              'Forwarded',
                              style: GoogleFonts.inter(
                                fontSize: 10,
                                color: Colors.grey,
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (msg.replyToMessage != null)
                      _buildReplyQuoteBlock(msg, !isSenderTeacher),
                    if (msg.attachmentUrl != null && !isDeleted)
                      _buildAttachment(msg, !isSenderTeacher),
                    if (msg.text != null && msg.text!.isNotEmpty)
                      Text(
                        msg.text!,
                        style: textStyle,
                      ),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        const Spacer(),
                        Text(
                          DateFormat('HH:mm').format(msg.createdAt.toLocal()),
                          style: GoogleFonts.inter(
                              color: isSenderTeacher
                                  ? AppColors.secondaryTextOf(context)
                                  : Colors.white70,
                              fontSize: 9.5),
                        ),
                        if (isMe) ...[
                          const SizedBox(width: 4),
                          if (msg.id.startsWith('temp_') && !_failedMessageIds.contains(msg.id))
                            const Icon(Icons.access_time_rounded, size: 10, color: Colors.white60)
                          else if (_failedMessageIds.contains(msg.id))
                            const Icon(Icons.error_outline_rounded, size: 11, color: Colors.redAccent)
                          else
                            Icon(
                              Icons.done_all,
                              size: 13,
                              color: msg.readAt != null
                                  ? const Color(0xFF34B7F1)
                                  : (isSenderTeacher ? Colors.grey : Colors.white70),
                            ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (_failedMessageIds.contains(msg.id))
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 4),
              child: GestureDetector(
                onTap: () => _retrySendMessage(msg),
                child: Text(
                  'Not sent — tap to retry',
                  style: GoogleFonts.inter(
                    color: Colors.redAccent,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
      ],
    ).animate().fadeIn(duration: 150.ms).slideY(begin: 0.05, end: 0);
  }

  Widget _buildAttachment(ChatMessage msg, bool isMe) {
    final type = msg.attachmentType;
    final url = msg.attachmentUrl!;
    final name = msg.attachmentName ?? 'Attachment';

    // ── Image: inline thumbnail → tap fullscreen ──────────────────────────
    if (type == 'image') {
      return GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => FileViewerPage(url: url, fileName: name, fileType: 'image'),
            ),
          );
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: CachedNetworkImage(
            imageUrl: url,
            width: 220,
            fit: BoxFit.cover,
            placeholder: (_, __) =>
                const SizedBox(height: 140, child: Center(child: Spinner())),
            errorWidget: (_, __, ___) => const Icon(Icons.broken_image),
          ),
        ),
      );
    }

    // ── Video: thumbnail + play button → tap player ───────────────────────
    if (type == 'video') {
      // Use Cloudinary video thumbnail (works for all uploaded videos)
      final thumbUrl = url.replaceAll('/upload/', '/upload/fl_screenshot,so_0/').replaceAll(RegExp(r'\.(mp4|mov|mkv|webm)$'), '.jpg');
      return GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => FileViewerPage(url: url, fileName: name, fileType: 'video'),
            ),
          );
        },
        child: Stack(
          alignment: Alignment.center,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: CachedNetworkImage(
                imageUrl: thumbUrl,
                width: 220,
                height: 140,
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(
                  width: 220, height: 140,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                errorWidget: (_, __, ___) => Container(
                  width: 220, height: 140,
                  color: AppColors.surface,
                  child: const Icon(Icons.videocam, size: 40, color: AppColors.textSecondary),
                ),
              ),
            ),
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.black54,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.play_arrow_rounded,
                  color: Colors.white, size: 30),
            ),
          ],
        ),
      );
    }

    // ── File card (pdf / doc / zip …) → tap opens browser/viewer ─────────
    final isPdf = type == 'pdf';
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => FileViewerPage(url: url, fileName: name, fileType: type),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isMe
              ? Colors.white.withAlpha(30)
              : AppColors.background.withAlpha(180),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: isMe
                  ? Colors.white24
                  : AppColors.primary.withAlpha(60)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 36, height: 36,
              decoration: BoxDecoration(
                color: isPdf
                    ? const Color(0xFFE53935).withAlpha(30)
                    : AppColors.primary.withAlpha(30),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                isPdf ? Icons.picture_as_pdf_rounded : Icons.insert_drive_file_rounded,
                color: isPdf ? const Color(0xFFE53935) : AppColors.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.inter(
                          color: isMe ? Colors.white : AppColors.textPrimary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500)),
                  Text('Tap to open',
                      style: GoogleFonts.inter(
                          color: isMe ? Colors.white60 : AppColors.textSecondary,
                          fontSize: 11)),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.open_in_new_rounded,
                size: 14,
                color: isMe ? Colors.white54 : AppColors.textSecondary),
          ],
        ),
      ),
    );
  }



  Widget _buildDateSep(DateTime dt) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 10),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withAlpha(20) : Colors.black.withAlpha(12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          _formatDate(dt),
          style: GoogleFonts.inter(
              color: isDark ? Colors.white70 : AppColors.textSecondary,
              fontSize: 10.5,
              fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  // ── Composer ──────────────────────────────────────────────────────────────

  Widget _buildComposer() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.only(
        left: 12,
        right: 12,
        top: 8,
        bottom: 12,
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (_pendingAttachmentUrl != null) _buildAttachPreview(),
        if (_uploadingAttachment)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinearProgressIndicator(
                  value: _uploadProgress > 0 ? _uploadProgress : null,
                  backgroundColor: AppColors.borderOf(context),
                  color: AppColors.primary,
                  minHeight: 3,
                ),
                const SizedBox(height: 2),
                Text(
                  _uploadTotalBytes > 0
                      ? 'Uploading ${fmtBytes(_uploadedBytes)} / ${fmtBytes(_uploadTotalBytes)}'
                      : 'Uploading…',
                  style: GoogleFonts.inter(
                      color: AppColors.secondaryTextOf(context), fontSize: 11),
                ),
              ],
            ),
          ),
        Row(children: [
          IconButton(
            icon: Icon(Icons.attach_file_rounded,
                color: _uploadingAttachment
                    ? AppColors.secondaryTextOf(context)
                    : AppColors.primary),
            onPressed:
                _uploadingAttachment ? null : _pickAndUploadAttachment,
          ),
          
          // Mic toggle — single tap starts/stops listening immediately;
          // long-press opens the language selector bottom sheet.
          // ValueListenableBuilder means ONLY this subtree rebuilds on each
          // ~50 ms sound-level update — the message list is completely still.
          Stack(
            clipBehavior: Clip.none,
            children: [
              ValueListenableBuilder<double>(
                valueListenable: _soundLevelNotifier,
                builder: (ctx, level, _) {
                  // Normalize speech_to_text level (-2 … +10 dB) to a 1.0–1.35
                  // scale range so the icon visibly "breathes" with the voice.
                  final scale = _isListening
                      ? 1.0 + ((level + 2.0).clamp(0.0, 12.0) / 12.0) * 0.35
                      : 1.0;
                  return Tooltip(
                    message: _isListening
                        ? 'Tap to stop · Long-press to change language'
                        : 'Tap to dictate · Long-press to change language',
                    child: GestureDetector(
                      key: _micButtonKey,
                      onTap: _handleMicTap,
                      onLongPress: _showLanguagePicker,
                      child: Padding(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                        child: AnimatedScale(
                          scale: scale,
                          duration: const Duration(milliseconds: 60),
                          curve: Curves.easeOut,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _isListening
                                  ? AppColors.error.withAlpha(20)
                                  : Colors.transparent,
                              boxShadow: _isListening
                                  ? [
                                      BoxShadow(
                                        color: AppColors.error.withAlpha(55),
                                        blurRadius:
                                            8.0 + level.clamp(0.0, 8.0) * 1.5,
                                        spreadRadius: 1,
                                      ),
                                    ]
                                  : null,
                            ),
                            child: Icon(
                              _isListening
                                  ? Icons.mic_rounded
                                  : Icons.mic_none_rounded,
                              color: _isListening
                                  ? AppColors.error
                                  : AppColors.secondaryTextOf(context),
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
              Positioned(
                top: 4,
                right: 4,
                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _getLanguageShortCode(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 8.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          // Bug 3 fix: ValueListenableBuilder isolates the TextField so that
          // speech partial results only rebuild the input row, not the full
          // message list or the rest of the screen.
          ValueListenableBuilder<String>(
            valueListenable: _dictationNotifier,
            builder: (context, _, __) {
              return Expanded(
                child: TextField(
                  controller: _msgCtrl,
                  minLines: 1,
                  maxLines: 4,
                  style: GoogleFonts.inter(
                      color: AppColors.primaryTextOf(context), fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: _isListening ? 'Listening\u2026' : 'Type a message...',
                    hintStyle: GoogleFonts.inter(
                        color: AppColors.secondaryTextOf(context), fontSize: 13.5),
                    filled: true,
                    fillColor: AppColors.surfaceOf(context),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide(color: AppColors.borderOf(context))),
                    enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide(color: AppColors.borderOf(context))),
                    focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: const BorderSide(color: AppColors.primary)),
                  ),
                  onChanged: (val) {
                    if (val.isNotEmpty && !_isTypingLocal) {
                      _isTypingLocal = true;
                      _sendTypingEvent(true);
                    } else if (val.isEmpty && _isTypingLocal) {
                      _isTypingLocal = false;
                      _sendTypingEvent(false);
                    }
                  },
                  onSubmitted: (_) => _sendMessage(),
                  textInputAction: TextInputAction.send,
                ),
              );
            },
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: _sending ? null : _sendMessage,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                gradient: kBrandGradient,
                shape: BoxShape.circle,
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x3D6366F1),
                    blurRadius: 6,
                    offset: Offset(0, 3),
                  ),
                ],
              ),
              child: _sending
                  ? const Spinner(size: 18, color: Colors.white)
                  : const Icon(Icons.send_rounded,
                      color: Colors.white, size: 16),
            ),
          ),
        ]),
      ]),
    );
  }

  Widget _buildAttachPreview() => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.primary.withAlpha(30),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.primary.withAlpha(80)),
        ),
        child: Row(children: [
          Icon(
            _pendingAttachmentType == 'image'
                ? Icons.image_rounded
                : _pendingAttachmentType == 'pdf'
                    ? Icons.picture_as_pdf_rounded
                    : Icons.attach_file_rounded,
            color: AppColors.primary,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _pendingAttachmentName ?? 'Attachment',
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.inter(
                  color: AppColors.textPrimary, fontSize: 13),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close,
                color: AppColors.textSecondary, size: 16),
            onPressed: () => setState(() {
              _pendingAttachmentUrl = null;
              _pendingAttachmentType = null;
              _pendingAttachmentName = null;
            }),
          ),
        ]),
      );

  // ── Helpers ────────────────────────────────────────────────────────────────

  String _formatDate(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final msgDay = DateTime(dt.year, dt.month, dt.day);
    if (msgDay == today) return 'Today';
    if (msgDay == today.subtract(const Duration(days: 1))) return 'Yesterday';
    return DateFormat('MMM d, y').format(dt);
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

// ─────────────────────────────────────────────────────────────────────────────
// Video player dialog with Chewie controls
// ─────────────────────────────────────────────────────────────────────────────
class _VideoPlayerDialog extends StatefulWidget {
  final String url;
  const _VideoPlayerDialog({required this.url});

  @override
  State<_VideoPlayerDialog> createState() => _VideoPlayerDialogState();
}

class _VideoPlayerDialogState extends State<_VideoPlayerDialog> {
  late final VideoPlayerController _vpc;
  ChewieController? _chewieCtrl;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _vpc = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    _vpc.initialize().then((_) {
      if (!mounted) return;
      setState(() {
        _chewieCtrl = ChewieController(
          videoPlayerController: _vpc,
          autoPlay: true,
          looping: false,
          allowMuting: true,
        );
        _ready = true;
      });
    });
  }

  @override
  void dispose() {
    _chewieCtrl?.dispose();
    _vpc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: _ready && _vpc.value.isInitialized
          ? _vpc.value.aspectRatio
          : 16 / 9,
      child: _ready && _chewieCtrl != null
          ? Chewie(controller: _chewieCtrl!)
          : const Center(child: CircularProgressIndicator(color: Colors.white)),
    );
  }
}

class _MiniProfileSheet extends StatefulWidget {
  final String userId;
  final String name;
  final String? avatarUrl;
  final String avatarColorHex;
  final bool isDark;

  const _MiniProfileSheet({
    required this.userId,
    required this.name,
    required this.avatarUrl,
    required this.avatarColorHex,
    required this.isDark,
  });

  @override
  State<_MiniProfileSheet> createState() => _MiniProfileSheetState();
}

class _MiniProfileSheetState extends State<_MiniProfileSheet> {
  bool _loading = true;
  String? _about;
  String? _qualification;
  String? _institution;
  String? _role;

  @override
  void initState() {
    super.initState();
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    try {
      final profile = await UserApi.getMiniProfile(widget.userId);
      if (mounted) {
        setState(() {
          _about = profile.about;
          _qualification = profile.qualification;
          _institution = profile.institution;
          _role = profile.role == Role.teacher ? 'Teacher' : 'Student';
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = widget.isDark ? const Color(0xFF1A1F30) : Colors.white;
    final textPrimary = widget.isDark ? Colors.white : AppColors.textPrimary;
    final textSecondary = widget.isDark ? Colors.white54 : AppColors.textSecondary;

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(bottom: 20),
            decoration: BoxDecoration(
              color: widget.isDark ? Colors.white24 : Colors.black12,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Avatar(
            name: widget.name,
            avatarColor: widget.avatarColorHex,
            avatarUrl: widget.avatarUrl,
            size: 80,
          ),
          const SizedBox(height: 12),
          Text(
            widget.name,
            style: GoogleFonts.poppins(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: textPrimary,
            ),
          ),
          if (_role != null) ...[
            const SizedBox(height: 4),
            Text(
              _role!,
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: AppColors.primary,
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: CircularProgressIndicator(),
            )
          else ...[
            if (_about != null && _about!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline_rounded, size: 18, color: textSecondary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _about!,
                        style: GoogleFonts.poppins(fontSize: 13, color: textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            if (_qualification != null && _qualification!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Icon(Icons.school_outlined, size: 18, color: textSecondary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _qualification!,
                        style: GoogleFonts.poppins(fontSize: 13, color: textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            if (_institution != null && _institution!.isNotEmpty)
              Row(
                children: [
                  Icon(Icons.business_outlined, size: 18, color: textSecondary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _institution!,
                      style: GoogleFonts.poppins(fontSize: 13, color: textSecondary),
                    ),
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}
