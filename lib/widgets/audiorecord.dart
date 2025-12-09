// ignore_for_file: use_build_context_synchronously, depend_on_referenced_packages, avoid_print
import 'package:audiorecordapp/database/database_helper.dart';
import 'package:audiorecordapp/widgets/pages/navbar_widget.dart';
import 'package:audiorecordapp/utils/translations.dart';
import 'package:flutter/material.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:async';

class Audiorecord extends StatefulWidget {
  final String language;

  const Audiorecord({super.key, this.language = 'en'});

  @override
  State<Audiorecord> createState() => _AudiorecordState();
}

class _AudiorecordState extends State<Audiorecord> {
  final AudioRecorder audioRecorder = AudioRecorder();
  bool _isRecording = false;
  String? audioPath;
  String statusMessage = "";
  int currentIndex = 0;
  Timer? _timer;
  int _recordingSeconds = 0;

  @override
  void initState() {
    super.initState();
    statusMessage = t('press_to_start');
  }

  String t(String key) => AppTranslations.get(key, widget.language);

  String _formatDuration(int seconds) {
    final minutes = seconds ~/ 60;
    final secs = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
  }

  Future<void> requestPermissions() async {
    await Permission.microphone.request();
  }

  Future<void> startRecording() async {
    try {
      await requestPermissions();
      if (await audioRecorder.hasPermission()) {
        final directory = await getApplicationDocumentsDirectory();
        final fileName = 'audio_${DateTime.now().millisecondsSinceEpoch}.m4a';
        audioPath = '${directory.path}/$fileName';

        await audioRecorder.start(
          const RecordConfig(encoder: AudioEncoder.aacLc),
          path: audioPath!,
        );

        _recordingSeconds = 0;
        _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
          setState(() {
            _recordingSeconds++;
          });
        });

        setState(() {
          _isRecording = true;
          statusMessage = t('recording');
        });
      } else {
        setState(() {
          statusMessage = t('mic_permission_denied');
        });
      }
    } catch (e) {
      setState(() {
        statusMessage = 'Error: $e';
      });
    }
  }

  Future<void> stopRecording() async {
    try {
      _timer?.cancel();
      final path = await audioRecorder.stop();
      if (path != null) {
        final filename = path.split('/').last;
        await DatabaseHelper.instance.insertRecording(
          filename: filename,
          filepath: path,
          transcription: null,
          createdAt: DateTime.now().toIso8601String(),
        );

        setState(() {
          _isRecording = false;
          statusMessage = t('recording_saved');
          audioPath = path;
          _recordingSeconds = 0;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(t('audio_saved')),
            backgroundColor: Colors.green,
          ),
        );

        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            setState(() {
              statusMessage = t('press_to_start');
            });
          }
        });
      }
    } catch (e) {
      _timer?.cancel();
      setState(() {
        _isRecording = false;
        statusMessage = 'Error stopping recording: $e';
        _recordingSeconds = 0;
      });
    }
  }

  void toggleRecording() {
    if (_isRecording) {
      stopRecording();
    } else {
      startRecording();
    }
  }

  void onTabChanged(int index) {
    if (index == 1) {
      Navigator.pushNamed(context, '/recordings').then((_) {
        setState(() {
          currentIndex = 0;
        });
      });
    } else if (index == 2) {
      Navigator.pushNamed(context, '/settings').then((_) {
        setState(() {
          currentIndex = 0;
        });
      });
    } else {
      setState(() {
        currentIndex = index;
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    audioRecorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(t('audio_record')),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.pushNamed(context, '/settings');
            },
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Text(
                statusMessage,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            if (_isRecording) ...[
              const SizedBox(height: 20.0),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: Colors.red.withValues(alpha: 0.3),
                    width: 2,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TweenAnimationBuilder(
                      tween: Tween<double>(begin: 0.0, end: 1.0),
                      duration: const Duration(milliseconds: 800),
                      builder: (context, double value, child) {
                        return Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.red.withValues(alpha: value),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _formatDuration(_recordingSeconds),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.red,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 50.0),
            GestureDetector(
              onTap: toggleRecording,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _isRecording ? Colors.red : Colors.blue,
                  boxShadow: [
                    BoxShadow(
                      color: (_isRecording ? Colors.red : Colors.blue)
                          .withValues(alpha: 0.5),
                      spreadRadius: 5,
                      blurRadius: 15,
                    ),
                  ],
                ),
                child: Icon(
                  _isRecording ? Icons.stop : Icons.mic,
                  size: 60,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 30.0),
            Text(
              _isRecording ? t('tap_to_stop') : t('tap_to_record'),
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavbarWidget(
        currentIndex: currentIndex,
        onTabChanged: onTabChanged,
        language: widget.language,
      ),
    );
  }
}
