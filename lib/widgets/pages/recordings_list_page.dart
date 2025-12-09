// ignore_for_file: use_build_context_synchronously, depend_on_referenced_packages, avoid_print

import 'dart:convert';
import 'dart:io';
import 'package:audiorecordapp/database/database_helper.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:audiorecordapp/utils/translations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';


class RecordingsListPage extends StatefulWidget {
  final String language;

  const RecordingsListPage({super.key, this.language = 'en'});

  @override
  State<RecordingsListPage> createState() => _RecordingsListPageState();
}

class _RecordingsListPageState extends State<RecordingsListPage>
    with WidgetsBindingObserver {
  List<FileSystemEntity> _recordings = [];
  bool _isLoading = true;
  final AudioPlayer _audioPlayer = AudioPlayer();
  String? _currentPlayingPath;
  bool _isPlaying = false;
  bool _isDisposed = false;

  final Map<String, String> _transcriptions = {};
  final Map<String, bool> _isTranscribing = {};

  Duration _currentPosition = Duration.zero;
  Duration _totalDuration = Duration.zero;

  // ✅ translation helper
  String t(String key) => AppTranslations.get(key, widget.language);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _audioPlayer.setReleaseMode(ReleaseMode.stop);
    _audioPlayer.setPlayerMode(PlayerMode.mediaPlayer);
    _loadRecordings();

    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (!_isDisposed) {
        setState(() {
          _isPlaying = state == PlayerState.playing;
        });
      }
    });

    _audioPlayer.onPositionChanged.listen((position) {
      if (!_isDisposed) {
        setState(() => _currentPosition = position);
      }
    });

    _audioPlayer.onDurationChanged.listen((duration) {
      if (!_isDisposed) {
        setState(() => _totalDuration = duration);
      }
    });

    _audioPlayer.onPlayerComplete.listen((event) {
      if (!_isDisposed) {
        setState(() {
          _isPlaying = false;
          _currentPosition = Duration.zero;
          _totalDuration = Duration.zero;
          if (_currentPlayingPath != null) {
            _transcribeAudio(_currentPlayingPath!);
          }
          _currentPlayingPath = null;
        });
      }
    });
  }

  Future<void> _loadRecordings() async {
    try {
      final dbRecordings = await DatabaseHelper.instance.getAllRecordings();
      List<FileSystemEntity> files = [];

      for (var record in dbRecordings) {
        final filepath = record['filepath'] as String;
        final file = File(filepath);
        if (file.existsSync()) {
          files.add(file);
        } else {
          await DatabaseHelper.instance.deleteRecording(filepath);
        }
      }

      setState(() {
        _recordings = files;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      print('❌ Error loading recordings: $e');
    }
  }

  Future<void> _togglePlayPause(String path) async {
    try {
      if (_currentPlayingPath == path && _isPlaying) {
        await _audioPlayer.pause();
      } else if (_currentPlayingPath == path && !_isPlaying) {
        await _audioPlayer.resume();
      } else {
        await _audioPlayer.stop();
        await _audioPlayer.play(DeviceFileSource(path));
        setState(() => _currentPlayingPath = path);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _stopPlaying() async {
    await _audioPlayer.stop();
    setState(() {
      _currentPlayingPath = null;
      _isPlaying = false;
      _currentPosition = Duration.zero;
      _totalDuration = Duration.zero;
    });
  }

  Future<void> _deleteRecording(String path) async {
    try {
      if (_currentPlayingPath == path) await _stopPlaying();
      await DatabaseHelper.instance.deleteRecording(path);
      final file = File(path);
      if (file.existsSync()) await file.delete();

      _transcriptions.remove(path);
      _isTranscribing.remove(path);
      _loadRecordings();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t('recording_deleted')), backgroundColor: Colors.red),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error deleting file: $e')),
      );
    }
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    return '${twoDigits(duration.inMinutes.remainder(60))}:${twoDigits(duration.inSeconds.remainder(60))}';
  }

  Future<void> _seekTo(Duration position) async {
    await _audioPlayer.seek(position);
  }

  String _getFileName(String path) => path.split('/').last;

  String _formatDate(String filename) {
    try {
      final timestamp = filename.replaceAll('audio_', '').replaceAll('.m4a', '');
      final date = DateTime.fromMillisecondsSinceEpoch(int.parse(timestamp));
      return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
    } catch (_) {
      return 'Unknown date';
    }
  }

  Future<void> _transcribeAudio(String path) async {
    if (_transcriptions.containsKey(path) || _isTranscribing[path] == true) return;
    if (_isDisposed) return;

    setState(() => _isTranscribing[path] = true);

    final file = File(path);
    if (!file.existsSync()) {
      setState(() => _isTranscribing[path] = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Audio file not found')));
      return;
    }

    final uri = Uri.parse('https://api.cntxt.tools/audio/transcribe');
    final request = http.MultipartRequest('POST', uri)
      ..headers['Authorization'] = 'Bearer sk-ctxt-731ee2330a4943d28498bf84644ff409'
      ..files.add(await http.MultipartFile.fromPath('file', path, contentType: MediaType('audio', 'mp4')))
      ..fields['model'] = 'munsit-1';

    try {
      final response = await request.send();
      final body = await response.stream.bytesToString();

      if (response.statusCode >= 200 && response.statusCode < 300) {
        final jsonResponse = json.decode(body);
        final transcription = jsonResponse['data']?['transcription'] ?? 'Unknown transcription';
        await DatabaseHelper.instance.updateTranscription(path, transcription);
        setState(() {
          _transcriptions[path] = transcription;
          _isTranscribing[path] = false;
        });
      } else {
        setState(() {
          _isTranscribing[path] = false;
        });
      }
    } catch (e) {
      setState(() => _isTranscribing[path] = false);
    }
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(t('copied_clipboard')), backgroundColor: Colors.green),
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(t('my_recordings')), centerTitle: true),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _recordings.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.mic_off, size: 80, color: Colors.grey),
                      const SizedBox(height: 20),
                      Text(t('no_recordings'),
                          style: const TextStyle(fontSize: 18, color: Colors.grey)),
                      const SizedBox(height: 10),
                      Text(t('record_first'),
                          style: const TextStyle(fontSize: 14, color: Colors.grey)),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _recordings.length,
                  itemBuilder: (context, index) {
                    final recording = _recordings[index];
                    final filename = _getFileName(recording.path);
                    final date = _formatDate(filename);
                    final isPlayingNow = _currentPlayingPath == recording.path;
                    final transcription = _transcriptions[recording.path];
                    final isTranscribing = _isTranscribing[recording.path] ?? false;

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      color: isPlayingNow ? Colors.blue.withValues(alpha: 0.1) : null,
                      child: Column(
                        children: [
                          ListTile(
                            leading: Icon(isPlayingNow ? Icons.graphic_eq : Icons.audiotrack,
                                color: Colors.blue),
                            title: Text('${t('recording_num')} ${index + 1}',
                                style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text(date),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: Icon(isPlayingNow && _isPlaying
                                      ? Icons.pause_circle_filled
                                      : Icons.play_circle_filled),
                                  color: Colors.blue,
                                  onPressed: () => _togglePlayPause(recording.path),
                                ),
                                IconButton(
                                  icon: Icon(Icons.text_snippet,
                                      color: isTranscribing ? Colors.grey : Colors.green),
                                  onPressed: isTranscribing
                                      ? null
                                      : () => _transcribeAudio(recording.path),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete, color: Colors.red),
                                  onPressed: () => showDialog(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title: Text(t('delete_recording')),
                                      content: Text(t('delete_confirm')),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(context),
                                          child: Text(t('cancel')),
                                        ),
                                        TextButton(
                                          onPressed: () {
                                            Navigator.pop(context);
                                            _deleteRecording(recording.path);
                                          },
                                          child: Text(t('delete'),
                                              style: const TextStyle(color: Colors.red)),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isPlayingNow && _totalDuration.inSeconds > 0)
                            Column(
                              children: [
                                Slider(
                                  value: _currentPosition.inSeconds.toDouble(),
                                  max: _totalDuration.inSeconds.toDouble(),
                                  onChanged: (value) =>
                                      _seekTo(Duration(seconds: value.toInt())),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(_formatDuration(_currentPosition)),
                                      Text(_formatDuration(_totalDuration)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          if (isTranscribing || transcription != null)
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.grey.withValues(alpha: 0.1),
                                borderRadius: const BorderRadius.only(
                                  bottomLeft: Radius.circular(12),
                                  bottomRight: Radius.circular(12),
                                ),
                              ),
                              child: isTranscribing
                                  ? Row(
                                      children: [
                                        const SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        ),
                                        const SizedBox(width: 12),
                                        Text(t('transcribing'),
                                            style: const TextStyle(
                                                fontStyle: FontStyle.italic,
                                                color: Colors.grey)),
                                      ],
                                    )
                                  : Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            const Icon(Icons.text_snippet,
                                                size: 16, color: Colors.green),
                                            const SizedBox(width: 8),
                                            Text(t('transcription'),
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 12,
                                                    color: Colors.green)),
                                            const Spacer(),
                                            IconButton(
                                              icon: const Icon(Icons.copy, size: 18),
                                              color: Colors.green,
                                              tooltip: t('copied_clipboard'),
                                              onPressed: () =>
                                                  _copyToClipboard(transcription!),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Text(transcription!,
                                            style:
                                                const TextStyle(fontSize: 14)),
                                      ],
                                    ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}
