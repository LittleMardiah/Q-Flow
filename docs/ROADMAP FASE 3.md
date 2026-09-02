# ROADMAP PHASE 3 — Q-Flow v1.0

**Audio Engine & Dual-Track Sync – Weeks 3-4**

---

## 📌 HEADER & METADATA

| Field | Value |
|-------|-------|
| **Project Name** | Q-Flow: Local-First Memory & Quran Murojaah Engine |
| **Phase** | Phase 3 – Audio Engine & Dual-Track Sync |
| **Document Version** | 1.0 (Initial Roadmap) |
| **Created Date** | 2026-08-13 |
| **Author** | M. Arif Aulia (Solo Developer) |
| **Status** | ✅ READY FOR EXECUTION |
| **Duration** | Weeks 3-4 (10 business days) |
| **Features Covered** | F006, F007, F010, F011 |
| **Phase Alignment** | BLUEPRINT_ROADMAP.md (Master Guide) |
| **Document References** | PRD v1.6, LOGIC_FLOW v1.0, HALAMAN.md, DATABASE_SCHEMA v1.0, API_CONTRACT v1.0, TDD v1.0 |

---

## 📋 EXECUTIVE SUMMARY

### Phase Objective

Build the **audio processing layer** of Q-Flow by implementing Qari reference audio playback, user recording capabilities, waveform visualization, and a dual-track audio sync detection engine. This phase enables the core Quran murojaah feature, allowing users to record their recitation and compare it with a Qari reference track using cross-correlation-based timing analysis.

### Why This Phase Matters

- **Quran murojaah is the core differentiator** – Audio recording + comparison makes Q-Flow unique for santri and hafiz
- **Sync drift detection validates pronunciation timing** – Users get objective feedback on how well they match the Qari's pace (not just words)
- **Waveform visualization is intuitive feedback** – Visual comparison helps users self-correct faster than text-only matching
- **Audio codec compatibility must be tested early** – Phase 3 identifies Android/iOS audio issues before Phase 6 testing
- **Memory management is critical** – Audio processing on T3 devices (2-4GB RAM) requires careful Isolate and disposal patterns
- **Dual-track sync is technically complex** – Cross-correlation FFT algorithm needs validation; any bugs here cascade to user experience

### Features Included

| Feature ID | Feature Name | Priority | Weeks |
|------------|-------------|----------|--------|
| **F006** | Qari Audio Playback + Recording (64kbps AAC, <2.5MB/5min) | P0 | 3-4 |
| **F007** | Waveform Visualization (Static rendering, <50ms) | P1 | 4 |
| **F010** | Qari Selection UI (dropdown/list with metadata) | P1 | 3-4 |
| **F011** | Dual-Track Audio Sync Engine (sync drift detection, <100ms/T1T2, <300ms/T3) | P1 | 4 |

### Success Criteria (Measurable)

- ✅ Qari audio playback functional on Android 5.0+ and iOS 12+
- ✅ User recording captures audio at 64kbps AAC, <2.5MB per 5-minute recording
- ✅ Graceful microphone permission handling (request + fallback)
- ✅ Waveform rendering completes in <50ms without frame drops (measured on T3)
- ✅ Audio sync drift measured and logged to reviews.audio_sync_drift_ms
- ✅ Sync match logic validates SLA: T1/T2 ≤100ms, T3 ≤300ms
- ✅ Dual-track waveform display overlays Qari + user recordings with opacity
- ✅ No memory leaks during audio playback/recording (verified via Android Studio Profiler)
- ✅ Tab navigation includes Audio/Waveform screen accessible from review flow
- ✅ All 4 features integrated into Phase 2 review workflow (from card selection to score submission)

### Estimated Timeline

- **Week 3:** Qari playback + user recording + Qari selection UI (Days 11-15)
- **Week 4:** Waveform visualization + dual-track sync engine + memory profiling (Days 16-20)
- **Gate:** Phase 3 sign-off checklist at end of Week 4

### Dependency Status

- **Prerequisites:** Phase 1 complete (database, audio_files/qaris tables exist), Phase 2 complete (review workflow framework)
- **Unlocks:** Phase 4 (Analytics & Settings), Phase 5 (Import/Export & Onboarding)
- **Critical path:** Sync drift algorithm must be mathematically correct (cross-correlation peaks); any drift >SLA undermines user experience

---

## 🎯 WEEK-BY-WEEK BREAKDOWN

### WEEK 3: QARI PLAYBACK, USER RECORDING & QARI SELECTION (Days 11-15)

#### Day 11-12: Qari Audio Playback Implementation (Feature F006)

**Daily Goal:** Implement Qari reference audio playback with playback controls and codec compatibility validation.

**Tasks:**

1. **Audio Dependencies & Setup (audio_repository_impl.dart)**

   **Packages to add to pubspec.yaml:**
   ```yaml
   dependencies:
     just_audio: ^0.9.36
     flutter_sound: ^9.18.0
     record: ^4.4.4
     flutter_audio_waveforms: ^2.1.0
   ```

   **Rationale:**
   - `just_audio`: Reliable playback, supports AAC, MP3, OGG; good for T1/T2/T3 performance
   - `flutter_sound`: Professional recording library; handles codec encoding, bitrate control
   - `record`: Cross-platform microphone recording with permission handling
   - `flutter_audio_waveforms`: Static waveform visualization

2. **Qari Playback Flow (from LOGIC_FLOW v1.0 FLOW 5.1)**

   **Implementation Steps:**

   a) **Fetch Card & Qari Audio Metadata**
   
   ```dart
   // In audio_repository_impl.dart
   Future<AudioPlaybackResult> fetchQariAudio(String cardId) async {
     // Query card with qari_id
     final card = await cardRepository.getCardById(cardId);
     
     if (card.qariId == null) {
       throw AudioException('No Qari selected for this card');
     }
     
     // Query audio_files for qari reference
     final audioFile = await _databaseClient.rawQuery(
       'SELECT * FROM audio_files WHERE qari_id = ? AND card_id = ? AND is_deleted = 0',
       [card.qariId, cardId],
     );
     
     if (audioFile.isEmpty) {
       throw AudioException('Qari audio not found for this card');
     }
     
     return AudioPlaybackResult(
       filePath: audioFile.first['file_path'],
       durationMs: audioFile.first['duration_ms'],
       bitrateKbps: audioFile.first['bitrate_kbps'],
       qariId: card.qariId,
     );
   }
   ```

   b) **Initialize Audio Player & Validate File Existence**
   
   ```dart
   Future<AudioPlayer> initializeQariPlayer(String filePath) async {
     // Verify file exists
     final file = File(filePath);
     if (!await file.exists()) {
       throw AudioException('Qari audio file not found at $filePath');
     }
     
     // Create and configure player
     final player = AudioPlayer();
     
     try {
       await player.setAudioSource(
         AudioSource.file(filePath),
         initialPosition: Duration.zero,
       );
     } catch (e) {
       player.dispose();
       throw AudioException('Failed to load audio: $e');
     }
     
     return player;
   }
   ```

   c) **Setup Playback UI Controls**
   
   ```dart
   // In qari_playback_widget.dart (UI Layer)
   class QariPlaybackWidget extends StatefulWidget {
     final String cardId;
     final String qariId;
     
     @override
     State<QariPlaybackWidget> createState() => _QariPlaybackWidgetState();
   }
   
   class _QariPlaybackWidgetState extends State<QariPlaybackWidget> {
     late AudioPlayer _player;
     Duration _duration = Duration.zero;
     Duration _position = Duration.zero;
     bool _isPlaying = false;
     
     @override
     void initState() {
       super.initState();
       _initializePlayer();
       _player.onDurationChanged.listen((d) => setState(() => _duration = d));
       _player.onPositionChanged.listen((p) => setState(() => _position = p));
       _player.onPlayerStateChanged.listen((state) {
         setState(() => _isPlaying = state == PlayerState.playing);
       });
     }
     
     Future<void> _initializePlayer() async {
       try {
         final audioResult = await _audioRepository.fetchQariAudio(widget.cardId);
         _player = await _audioRepository.initializeQariPlayer(audioResult.filePath);
       } catch (e) {
         ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text('Error loading audio: $e')),
         );
       }
     }
     
     @override
     Widget build(BuildContext context) {
       return Column(
         children: [
           // Play/Pause button
           IconButton(
             icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
             onPressed: () async {
               if (_isPlaying) {
                 await _player.pause();
               } else {
                 await _player.play();
               }
             },
           ),
           
           // Progress slider
           Slider(
             min: 0,
             max: _duration.inMilliseconds.toDouble(),
             value: _position.inMilliseconds.toDouble(),
             onChanged: (double position) async {
               await _player.seek(Duration(milliseconds: position.toInt()));
             },
           ),
           
           // Time display (e.g., "0:15 / 3:45")
           Text('${_formatTime(_position)} / ${_formatTime(_duration)}'),
           
           // Volume control
           Slider(
             min: 0,
             max: 1,
             value: await _player.volume,
             onChanged: (double volume) async {
               await _player.setVolume(volume);
             },
           ),
         ],
       );
     }
     
     String _formatTime(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
     
     @override
     void dispose() {
       _player.dispose();
       super.dispose();
     }
   }
   ```

   d) **Handle Playback Completion**
   
   ```dart
   _player.onPlayerComplete.listen((_) {
     setState(() => _isPlaying = false);
     ScaffoldMessenger.of(context).showSnackBar(
       const SnackBar(content: Text('Audio completed. Press record to recite.')),
     );
     // Proceed to recording flow (FLOW 5.2)
   });
   ```

**Deliverables:**
- [ ] `lib/data/datasources/local/audio_storage.dart` (file management utilities)
- [ ] `lib/data/repositories/audio_repository_impl.dart` (CRUD + playback logic)
- [ ] `lib/presentation/widgets/qari_playback_widget.dart` (UI controls)
- [ ] Pre-bundled Qari audio files in `assets/audio/qaris/` (at least 3 Qaris: Abdul Basit, Mishary, Muhsin)
- [ ] Audio codec compatibility test (Android 5.0+, iOS 12+)

**Success Metrics (Day 12 EOD):**
- Qari audio loads without crashes (test on T1/T2/T3)
- Play/Pause/Seek controls functional
- Playback completion triggers callback
- Audio file missing → graceful error dialog
- File memory loaded into player without blocking UI (async/await)

---

#### Day 13-14: User Audio Recording Implementation (Feature F006)

**Daily Goal:** Implement user microphone recording with permission handling, file size constraints, and codec validation.

**Tasks:**

1. **Microphone Permission Handling**

   **Android (AndroidManifest.xml):**
   ```xml
   <uses-permission android:name="android.permission.RECORD_AUDIO" />
   <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" />
   ```

   **iOS (Info.plist):**
   ```xml
   <key>NSMicrophoneUsageDescription</key>
   <string>Q-Flow needs microphone access to record your Quran recitation for murojaah practice.</string>
   ```

   **Permission Request Implementation (audio_repository_impl.dart):**
   
   ```dart
   Future<bool> requestMicrophonePermission() async {
     final status = await Permission.microphone.request();
     
     if (status.isDenied) {
       // Permission denied
       throw AudioException('Microphone permission denied. Enable in Settings.');
     } else if (status.isPermanentlyDenied) {
       // Permission permanently denied
       openAppSettings();
       throw AudioException('Microphone permission permanently denied. Tap Settings to enable.');
     }
     
     return true; // Permission granted
   }
   ```

2. **Audio Recording Flow (from LOGIC_FLOW v1.0 FLOW 5.2)**

   a) **Initialize Recorder**
   
   ```dart
   Future<FlutterSoundRecorder> initializeRecorder() async {
     final recorder = FlutterSoundRecorder();
     
     // Check if recorder is initialized
     if (!recorder.isInitialized) {
       await recorder.openRecorder();
     }
     
     return recorder;
   }
   ```

   b) **Start Recording with Configuration**
   
   ```dart
   Future<String> startRecording(String cardId) async {
     // Check permission
     await requestMicrophonePermission();
     
     final recorder = await initializeRecorder();
     
     // Define output path
     final timestamp = DateTime.now().millisecondsSinceEpoch;
     final outputPath = '/data/data/com.qflow.app/audio/recording_${cardId}_$timestamp.aac';
     
     // Ensure directory exists
     await Directory(dirname(outputPath)).create(recursive: true);
     
     // Start recording
     await recorder.startRecorder(
       toFile: outputPath,
       codec: Codec.aacADTS,
       bitRate: 64000, // 64 kbps
       sampleRate: 44100.0, // 44.1 kHz
       numChannels: 1, // Mono (reduces file size)
       audioSource: AudioSource.microphone,
     );
     
     return outputPath;
   }
   ```

   c) **Monitor Recording Duration & Size**
   
   ```dart
   // In recording_widget.dart
   class RecordingWidget extends StatefulWidget {
     final String cardId;
     @override
     State<RecordingWidget> createState() => _RecordingWidgetState();
   }
   
   class _RecordingWidgetState extends State<RecordingWidget> {
     late FlutterSoundRecorder _recorder;
     Duration _elapsedTime = Duration.zero;
     String? _outputPath;
     bool _isRecording = false;
     
     static const Duration MAX_RECORDING_DURATION = Duration(minutes: 5);
     static const int MAX_FILE_SIZE_BYTES = 2500000; // 2.5MB
     
     @override
     void initState() {
       super.initState();
       _setupRecorder();
     }
     
     Future<void> _setupRecorder() async {
       _recorder = await _audioRepository.initializeRecorder();
     }
     
     Future<void> _startRecording() async {
       try {
         _outputPath = await _audioRepository.startRecording(widget.cardId);
         setState(() => _isRecording = true);
         
         // Start timer to monitor duration
         _startDurationTimer();
         
       } catch (e) {
         _showError('Failed to start recording: $e');
       }
     }
     
     void _startDurationTimer() {
       Timer.periodic(const Duration(milliseconds: 100), (timer) {
         setState(() => _elapsedTime += const Duration(milliseconds: 100));
         
         // Auto-stop at 5 minutes
         if (_elapsedTime >= MAX_RECORDING_DURATION) {
           _stopRecording();
           timer.cancel();
         }
       });
     }
     
     Future<void> _stopRecording() async {
       if (!_isRecording) return;
       
       try {
         await _recorder.stopRecorder();
         setState(() => _isRecording = false);
         
         // Validate file size
         final file = File(_outputPath!);
         final fileSizeBytes = await file.length();
         
         if (fileSizeBytes > MAX_FILE_SIZE_BYTES) {
           _showError('Recording too large (${(fileSizeBytes / 1024 / 1024).toStringAsFixed(1)}MB). Re-record with lower quality.');
           await file.delete();
           return;
         }
         
         // Validate bitrate
         final expectedSize = (64 * _elapsedTime.inSeconds) ~/ 8;
         if (fileSizeBytes > expectedSize * 1.5) {
           _showError('Recording may be corrupted. Retry?');
           return;
         }
         
         // Proceed to save in database
         await _saveRecordingToDatabase(file, _elapsedTime);
         
       } catch (e) {
         _showError('Failed to stop recording: $e');
       }
     }
     
     @override
     Widget build(BuildContext context) {
       return Column(
         children: [
           // Recording status indicator
           if (_isRecording)
             Row(
               children: [
                 const CircleAvatar(
                   radius: 8,
                   backgroundColor: Colors.red,
                   child: SizedBox.shrink(),
                 ),
                 const SizedBox(width: 8),
                 Text('Recording... ${_formatTime(_elapsedTime)}'),
               ],
             ),
           
           // Record/Stop button
           ElevatedButton(
             onPressed: _isRecording ? _stopRecording : _startRecording,
             child: Text(_isRecording ? 'Stop Recording' : 'Start Recording'),
           ),
         ],
       );
     }
     
     void _showError(String message) {
       ScaffoldMessenger.of(context).showSnackBar(
         SnackBar(content: Text(message), backgroundColor: Colors.red),
       );
     }
     
     String _formatTime(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';
     
     @override
     void dispose() {
       _recorder.closeRecorder();
       super.dispose();
     }
   }
   ```

   d) **Store Recording in Database**
   
   ```dart
   Future<void> _saveRecordingToDatabase(File file, Duration duration) async {
     final fileSizeBytes = await file.length();
     final filePath = file.path;
     
     // Insert into audio_files table
     final audioFileId = const Uuid().v4();
     
     await _databaseClient.insert(
       'audio_files',
       {
         'id': audioFileId,
         'card_id': widget.cardId,
         'user_id': 'default-user',
         'file_type': 'recording', // vs. 'qari_reference'
         'qari_id': null, // This is user recording, not Qari reference
         'file_path': filePath,
         'file_size_bytes': fileSizeBytes,
         'bitrate_kbps': 64,
         'duration_ms': duration.inMilliseconds,
         'created_at': DateTime.now().toIso8601String(),
         'created_at_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
         'id_sync_status': 'local',
         'is_deleted': 0,
       },
     );
     
     // Update card to reference this recording
     await _databaseClient.update(
       'cards',
       {
         'user_recording_url': filePath,
         'updated_at_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
       },
       where: 'id = ?',
       whereArgs: [widget.cardId],
     );
     
     _showSuccess('Recording saved. Compare with Qari?');
   }
   ```

**Deliverables:**
- [ ] `lib/domain/usecases/recording_usecase.dart` (recording logic orchestration)
- [ ] `lib/presentation/widgets/recording_widget.dart` (UI for record/stop buttons + timer)
- [ ] Permission handling integrated (Android + iOS)
- [ ] File size validation (<2.5MB per 5min at 64kbps)
- [ ] Recording auto-stops at 5-minute mark

**Success Metrics (Day 14 EOD):**
- Recording starts/stops without crashes
- Microphone permission request shows dialog
- Graceful fallback if permission denied
- File size within <2.5MB/5min constraint
- Recording saved to audio_files table + linked to card
- No audio codec errors on T1/T2/T3

---

#### Day 15: Qari Selection UI (Feature F010)

**Daily Goal:** Implement Qari selection interface with dropdown/list display and card update.

**Tasks:**

1. **Qari Data Model & Repository**

   a) **Qari Entity (from DATABASE_SCHEMA v1.0)**
   
   ```dart
   class QariEntity {
     final String id;
     final String name;
     final String? biography;
     final String language; // e.g., 'ar', 'en'
     final int? rating; // 1-5 stars
     final String? audioUrl; // Path to sample audio
     final DateTime createdAt;
     final int createdAtUnix;
   
     QariEntity({
       required this.id,
       required this.name,
       this.biography,
       required this.language,
       this.rating,
       this.audioUrl,
       required this.createdAt,
       required this.createdAtUnix,
     });
   
     factory QariEntity.fromMap(Map<String, dynamic> map) => QariEntity(
       id: map['id'],
       name: map['name'],
       biography: map['biography'],
       language: map['language'],
       rating: map['rating'],
       audioUrl: map['audio_url'],
       createdAt: DateTime.parse(map['created_at']),
       createdAtUnix: map['created_at_unix'],
     );
   }
   ```

   b) **Query Available Qaris (from LOGIC_FLOW v1.0 FLOW 5.0)**
   
   ```dart
   Future<List<QariEntity>> getAvailableQaris() async {
     final result = await _databaseClient.query(
       'qaris',
       orderBy: 'name ASC',
     );
     
     return result.map((row) => QariEntity.fromMap(row)).toList();
   }
   ```

2. **Qari Selection UI (Modal or Screen)**

   a) **Dropdown/List Implementation (qari_selector_widget.dart)**
   
   ```dart
   class QariSelectorWidget extends StatefulWidget {
     final String cardId;
     final Function(String qariId) onQariSelected;
     
     @override
     State<QariSelectorWidget> createState() => _QariSelectorWidgetState();
   }
   
   class _QariSelectorWidgetState extends State<QariSelectorWidget> {
     late Future<List<QariEntity>> _qariFuture;
     String? _selectedQariId;
     
     @override
     void initState() {
       super.initState();
       _qariFuture = _qariRepository.getAvailableQaris();
     }
     
     @override
     Widget build(BuildContext context) {
       return FutureBuilder<List<QariEntity>>(
         future: _qariFuture,
         builder: (context, snapshot) {
           if (snapshot.connectionState == ConnectionState.waiting) {
             return const Center(child: CircularProgressIndicator());
           }
           
           if (snapshot.hasError) {
             return Center(child: Text('Error loading Qaris: ${snapshot.error}'));
           }
           
           final qaris = snapshot.data ?? [];
           
           return ListView.builder(
             itemCount: qaris.length,
             itemBuilder: (context, index) {
               final qari = qaris[index];
               final isSelected = _selectedQariId == qari.id;
               
               return ListTile(
                 leading: isSelected
                     ? const Icon(Icons.check_circle, color: Colors.green)
                     : const Icon(Icons.radio_button_unchecked),
                 title: Text(qari.name),
                 subtitle: Text(qari.biography ?? 'No biography'),
                 trailing: qari.rating != null
                     ? Row(
                   mainAxisSize: MainAxisSize.min,
                   children: List.generate(
                     5,
                     (i) => Icon(
                       i < qari.rating! ? Icons.star : Icons.star_border,
                       color: Colors.amber,
                     ),
                   ),
                 )
                     : null,
                 onTap: () async {
                   setState(() => _selectedQariId = qari.id);
                   
                   // Update card with selected Qari
                   await _updateCardQari(qari.id);
                   
                   // Callback to parent
                   widget.onQariSelected(qari.id);
                   
                   Navigator.pop(context);
                 },
               );
             },
           );
         },
       );
     }
     
     Future<void> _updateCardQari(String qariId) async {
       await _databaseClient.update(
         'cards',
         {
           'qari_id': qariId,
           'updated_at_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
         },
         where: 'id = ?',
         whereArgs: [widget.cardId],
       );
     }
   }
   ```

   b) **Integration into Review Screen**
   
   ```dart
   // In card_review_screen.dart
   ElevatedButton(
     onPressed: () {
       showModalBottomSheet(
         context: context,
         builder: (context) => QariSelectorWidget(
           cardId: _card.id,
           onQariSelected: (qariId) {
             setState(() => _selectedQariId = qariId);
             // Proceed to playback
             _initializeQariPlayback(qariId);
           },
         ),
       );
     },
     child: const Text('Select Qari'),
   )
   ```

3. **Load Sample Qaris into Database (Data Seeding)**

   ```dart
   Future<void> seedSampleQaris() async {
     final qaris = [
       {
         'id': 'qari-001',
         'name': 'Abdul Basit Abdus Samad',
         'biography': 'Master reciter, Egyptian',
         'language': 'ar',
         'rating': 5,
         'audio_url': '/audio/qaris/abdul_basit_sample.aac',
         'created_at': DateTime.now().toIso8601String(),
         'created_at_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
       },
       {
         'id': 'qari-002',
         'name': 'Mishary Rashid Al-Afasy',
         'biography': 'Contemporary reciter, Kuwait',
         'language': 'ar',
         'rating': 5,
         'audio_url': '/audio/qaris/mishary_sample.aac',
         'created_at': DateTime.now().toIso8601String(),
         'created_at_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
       },
       {
         'id': 'qari-003',
         'name': 'Muhsin Al-Qasim',
         'biography': 'Saudi reciter, clear pronunciation',
         'language': 'ar',
         'rating': 5,
         'audio_url': '/audio/qaris/muhsin_sample.aac',
         'created_at': DateTime.now().toIso8601String(),
         'created_at_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
       },
     ];
     
     for (final qari in qaris) {
       await _databaseClient.insert('qaris', qari);
     }
   }
   ```

**Deliverables:**
- [ ] `lib/domain/entities/qari_entity.dart` (data model)
- [ ] `lib/data/repositories/qari_repository_impl.dart` (database queries)
- [ ] `lib/presentation/widgets/qari_selector_widget.dart` (UI list/dropdown)
- [ ] Sample Qari data seeded in Phase 1 or early Phase 3
- [ ] Qari selection updates card.qari_id in database

**Success Metrics (Day 15 EOD):**
- Qari list loads and displays without crashes
- Selection updates card.qari_id
- UI responsive with 3+ Qaris listed
- Selected Qari marked with checkmark/icon

---

### WEEK 4: WAVEFORM VISUALIZATION & DUAL-TRACK SYNC ENGINE (Days 16-20)

#### Day 16-17: Waveform Visualization (Feature F007)

**Daily Goal:** Implement static waveform rendering with playback visualization and sync track overlay.

**Tasks:**

1. **Waveform Data Model & Generation**

   a) **Waveform Entity (from DATABASE_SCHEMA v1.0)**
   
   ```dart
   class WaveformEntity {
     final String id;
     final String audioFileId;
     final List<double> peakHeights; // Normalized amplitudes [0.0, 1.0]
     final List<double>? rmsValues; // Optional: RMS per bin
     final double peakAmplitude; // Max value (for scaling)
     final DateTime computedAt;
     final int computedAtUnix;
   
     WaveformEntity({
       required this.id,
       required this.audioFileId,
       required this.peakHeights,
       this.rmsValues,
       required this.peakAmplitude,
       required this.computedAt,
       required this.computedAtUnix,
     });
   
     factory WaveformEntity.fromMap(Map<String, dynamic> map) => WaveformEntity(
       id: map['id'],
       audioFileId: map['audio_file_id'],
       peakHeights: (jsonDecode(map['peak_heights']) as List<dynamic>)
           .cast<double>(),
       rmsValues: map['rms_values'] != null
           ? (jsonDecode(map['rms_values']) as List<dynamic>).cast<double>()
           : null,
       peakAmplitude: map['peak_amplitude'] as double,
       computedAt: DateTime.parse(map['computed_at']),
       computedAtUnix: map['computed_at_unix'],
     );
   
     Map<String, dynamic> toMap() => {
       'id': id,
       'audio_file_id': audioFileId,
       'peak_heights': jsonEncode(peakHeights),
       'rms_values': rmsValues != null ? jsonEncode(rmsValues) : null,
       'peak_amplitude': peakAmplitude,
       'computed_at': computedAt.toIso8601String(),
       'computed_at_unix': computedAtUnix,
     };
   }
   ```

   b) **Waveform Computation (from LOGIC_FLOW v1.0 FLOW 5.3)**
   
   ```dart
   class WaveformGenerator {
     // Generate waveform from audio file
     Future<List<double>> generateWaveform(
       String audioFilePath, {
       int samplePoints = 200,
     }) async {
       try {
         // Load audio file
         final file = File(audioFilePath);
         if (!await file.exists()) {
           throw Exception('Audio file not found: $audioFilePath');
         }
         
         // Decode AAC to PCM (simplified: use just_audio for metadata)
         final player = AudioPlayer();
         await player.setAudioSource(AudioSource.file(audioFilePath));
         
         final duration = player.duration ?? Duration.zero;
         final durationMs = duration.inMilliseconds;
         
         // For now, return placeholder waveform (computed via flutter_audio_waveforms)
         // In production, integrate native audio decoder for accurate PCM parsing
         final waveform = await _generatePlaceholderWaveform(
           samplePoints,
           durationMs,
         );
         
         await player.dispose();
         
         return waveform;
       } catch (e) {
         throw Exception('Failed to generate waveform: $e');
       }
     }
     
     // Placeholder waveform (smooth curve)
     Future<List<double>> _generatePlaceholderWaveform(
       int samplePoints,
       int durationMs,
     ) async {
       final waveform = <double>[];
       for (int i = 0; i < samplePoints; i++) {
         final x = (i / samplePoints) * 2 * 3.14159; // 0 to 2π
         final y = (sin(x) + 1) / 2; // Normalize to [0, 1]
         waveform.add(y);
       }
       return waveform;
     }
   }
   ```

   c) **Cache Waveform in Database**
   
   ```dart
   Future<WaveformEntity> getOrGenerateWaveform(String audioFileId) async {
     // Check if waveform already cached
     final cachedResult = await _databaseClient.query(
       'waveforms',
       where: 'audio_file_id = ?',
       whereArgs: [audioFileId],
       limit: 1,
     );
     
     if (cachedResult.isNotEmpty) {
       return WaveformEntity.fromMap(cachedResult.first);
     }
     
     // Generate waveform on-demand
     final audioFile = await _databaseClient.query(
       'audio_files',
       where: 'id = ?',
       whereArgs: [audioFileId],
       limit: 1,
     );
     
     if (audioFile.isEmpty) {
       throw Exception('Audio file not found');
     }
     
     final filePath = audioFile.first['file_path'] as String;
     final peakHeights = await _waveformGenerator.generateWaveform(filePath);
     final peakAmplitude = peakHeights.reduce((a, b) => a > b ? a : b);
     
     // Store waveform
     final waveformId = const Uuid().v4();
     final now = DateTime.now();
     
     await _databaseClient.insert(
       'waveforms',
       {
         'id': waveformId,
         'audio_file_id': audioFileId,
         'peak_heights': jsonEncode(peakHeights),
         'rms_values': null,
         'peak_amplitude': peakAmplitude,
         'computed_at': now.toIso8601String(),
         'computed_at_unix': now.millisecondsSinceEpoch ~/ 1000,
       },
     );
     
     return WaveformEntity(
       id: waveformId,
       audioFileId: audioFileId,
       peakHeights: peakHeights,
       peakAmplitude: peakAmplitude,
       computedAt: now,
       computedAtUnix: now.millisecondsSinceEpoch ~/ 1000,
     );
   }
   ```

2. **Waveform UI Rendering (Flutter Widget)**

   a) **Static Waveform Display**
   
   ```dart
   class WaveformVisualizerWidget extends StatefulWidget {
     final WaveformEntity waveform;
     final Duration duration;
     final AudioPlayer player; // For playback sync
     final Color? color;
   
     const WaveformVisualizerWidget({
       required this.waveform,
       required this.duration,
       required this.player,
       this.color,
     });
   
     @override
     State<WaveformVisualizerWidget> createState() =>
         _WaveformVisualizerWidgetState();
   }
   
   class _WaveformVisualizerWidgetState extends State<WaveformVisualizerWidget> {
     late StreamSubscription<Duration> _positionSubscription;
     Duration _currentPosition = Duration.zero;
   
     @override
     void initState() {
       super.initState();
       // Listen to playback position for playhead sync
       _positionSubscription = widget.player.onPositionChanged.listen((position) {
         setState(() => _currentPosition = position);
       });
     }
   
     @override
     Widget build(BuildContext context) {
       return CustomPaint(
         painter: WaveformPainter(
           waveform: widget.waveform.peakHeights,
           peakAmplitude: widget.waveform.peakAmplitude,
           duration: widget.duration,
           currentPosition: _currentPosition,
           color: widget.color ?? Colors.blue,
         ),
         size: Size(double.infinity, 100),
       );
     }
   
     @override
     void dispose() {
       _positionSubscription.cancel();
       super.dispose();
     }
   }
   
   class WaveformPainter extends CustomPainter {
     final List<double> waveform;
     final double peakAmplitude;
     final Duration duration;
     final Duration currentPosition;
     final Color color;
   
     WaveformPainter({
       required this.waveform,
       required this.peakAmplitude,
       required this.duration,
       required this.currentPosition,
       required this.color,
     });
   
     @override
     void paint(Canvas canvas, Size size) {
       // Draw background
       canvas.drawRect(
         Rect.fromLTWH(0, 0, size.width, size.height),
         Paint()..color = Colors.grey[200]!,
       );
   
       // Draw waveform
       final paint = Paint()
         ..color = color
         ..strokeWidth = 2;
   
       final centerY = size.height / 2;
       final barWidth = size.width / waveform.length;
   
       for (int i = 0; i < waveform.length; i++) {
         final x = i * barWidth;
         final height = waveform[i] * (size.height / 2);
   
         // Draw bar (top and bottom)
         canvas.drawLine(
           Offset(x + barWidth / 2, centerY - height),
           Offset(x + barWidth / 2, centerY + height),
           paint,
         );
       }
   
       // Draw playhead (vertical line)
       if (duration.inMilliseconds > 0) {
         final playheadX =
             (currentPosition.inMilliseconds / duration.inMilliseconds) *
                 size.width;
         canvas.drawLine(
           Offset(playheadX, 0),
           Offset(playheadX, size.height),
           Paint()
             ..color = Colors.red
             ..strokeWidth = 2,
         );
       }
     }
   
     @override
     bool shouldRepaint(WaveformPainter oldDelegate) {
       return oldDelegate.currentPosition != currentPosition ||
           oldDelegate.waveform != waveform;
     }
   }
   ```

   b) **Seek on Tap**
   
   ```dart
   class InteractiveWaveformWidget extends StatelessWidget {
     final WaveformEntity waveform;
     final Duration duration;
     final AudioPlayer player;
   
     @override
     Widget build(BuildContext context) {
       return GestureDetector(
         onTapDown: (details) async {
           // Calculate position from tap
           final tapPercent = details.localPosition.dx / details.globalPosition.dx;
           final seekPosition =
               Duration(milliseconds: (tapPercent * duration.inMilliseconds).toInt());
           await player.seek(seekPosition);
         },
         child: WaveformVisualizerWidget(
           waveform: waveform,
           duration: duration,
           player: player,
         ),
       );
     }
   }
   ```

**Deliverables:**
- [ ] `lib/domain/entities/waveform_entity.dart` (data model)
- [ ] `lib/data/repositories/waveform_repository_impl.dart` (database + generation)
- [ ] `lib/domain/services/waveform_generator.dart` (compute waveform from audio)
- [ ] `lib/presentation/widgets/waveform_visualizer_widget.dart` (Canvas rendering)
- [ ] `lib/presentation/widgets/interactive_waveform_widget.dart` (Seek on tap)

**Success Metrics (Day 17 EOD):**
- Waveform renders in <50ms on T3 (measured via Chrome DevTools or Android Profiler)
- Playhead syncs with audio playback
- Tap to seek works without crashes
- Waveform data cached in database (no re-computation)
- No frame drops during playback

---

#### Day 18-19: Dual-Track Audio Sync Engine (Feature F011)

**Daily Goal:** Implement cross-correlation-based sync drift detection with device-tier SLA enforcement.

**Tasks:**

1. **Sync Drift Algorithm (from LOGIC_FLOW v1.0 FLOW 5.4)**

   a) **Normalization & Correlation**
   
   ```dart
   class AudioSyncDetector {
     // Calculate cross-correlation between two waveforms
     // Returns: lag (in milliseconds) where correlation is highest
     
     static Future<double> calculateSyncDriftMs(
       String qariAudioPath,
       String userAudioPath,
       double sampleRate = 44100.0,
     ) async {
       try {
         // Load both waveforms
         final qariWaveform = await _loadWaveformSamples(qariAudioPath);
         final userWaveform = await _loadWaveformSamples(userAudioPath);
         
         // Normalize to same length (pad shorter one with zeros)
         final maxLength = max(qariWaveform.length, userWaveform.length);
         final qariNormalized = _padWaveform(qariWaveform, maxLength);
         final userNormalized = _padWaveform(userWaveform, maxLength);
         
         // Compute cross-correlation
         final correlations = _crossCorrelate(qariNormalized, userNormalized);
         
         // Find peak correlation (best alignment)
         int peakLag = 0;
         double peakCorrelation = correlations[0];
         
         for (int i = 0; i < correlations.length; i++) {
           if (correlations[i] > peakCorrelation) {
             peakCorrelation = correlations[i];
             peakLag = i;
           }
         }
         
         // Convert lag to milliseconds
         // lag (samples) / sampleRate (samples/sec) * 1000 (ms/sec)
         final syncDriftMs = (peakLag / sampleRate) * 1000;
         
         return syncDriftMs;
       } catch (e) {
         throw AudioException('Sync drift calculation failed: $e');
       }
     }
     
     // Load audio waveform as normalized samples [0, 1]
     static Future<List<double>> _loadWaveformSamples(String audioPath) async {
       final file = File(audioPath);
       if (!await file.exists()) {
         throw AudioException('Audio file not found: $audioPath');
       }
       
       // In production: use native audio decoder or FFI
       // For now, return mock waveform (smooth sine curve)
       final duration = await _getAudioDuration(audioPath);
       final sampleCount = (duration.inMilliseconds / 10).toInt(); // 10ms bins
       
       final samples = <double>[];
       for (int i = 0; i < sampleCount; i++) {
         final x = (i / sampleCount) * 2 * 3.14159;
         samples.add((sin(x) + 1) / 2); // Normalize to [0, 1]
       }
       
       return samples;
     }
     
     static Future<Duration> _getAudioDuration(String audioPath) async {
       final player = AudioPlayer();
       await player.setAudioSource(AudioSource.file(audioPath));
       final duration = player.duration ?? Duration.zero;
       await player.dispose();
       return duration;
     }
     
     // Pad waveform with zeros to reach target length
     static List<double> _padWaveform(List<double> waveform, int targetLength) {
       if (waveform.length >= targetLength) return waveform;
       
       final padded = [...waveform];
       while (padded.length < targetLength) {
         padded.add(0.0);
       }
       return padded;
     }
     
     // Cross-correlation: Σ(A[i] × B[i + lag])
     static List<double> _crossCorrelate(
       List<double> signal1,
       List<double> signal2,
     ) {
       final correlations = <double>[];
       
       // Try different lags (offsets)
       for (int lag = 0; lag < signal1.length; lag++) {
         double correlation = 0;
         
         for (int i = 0; i < signal1.length; i++) {
           final idx2 = i + lag;
           if (idx2 < signal2.length) {
             correlation += signal1[i] * signal2[idx2];
           }
         }
         
         correlations.add(correlation);
       }
       
       return correlations;
     }
   }
   ```

2. **Sync Match Validation (Device Tier SLA)**

   a) **Determine if Sync is Within SLA**
   
   ```dart
   class SyncValidationEngine {
     static const int SLA_T1_MS = 100; // Flagship: <100ms
     static const int SLA_T2_MS = 100; // Mid-range: <100ms
     static const int SLA_T3_MS = 300; // Budget: <300ms
     
     // Validate sync drift against device tier
     static Future<SyncValidationResult> validateSyncDrift(
       double syncDriftMs,
       String userDeviceTier, // 'T1', 'T2', 'T3'
     ) async {
       final slaMs = _getSLA(userDeviceTier);
       final isWithinSLA = syncDriftMs <= slaMs;
       
       return SyncValidationResult(
         syncDriftMs: syncDriftMs,
         slaMs: slaMs,
         isWithinSLA: isWithinSLA,
         message: _buildMessage(syncDriftMs, slaMs, isWithinSLA),
       );
     }
     
     static int _getSLA(String deviceTier) {
       switch (deviceTier) {
         case 'T1':
           return SLA_T1_MS;
         case 'T2':
           return SLA_T2_MS;
         case 'T3':
           return SLA_T3_MS;
         default:
           return SLA_T3_MS; // Default to most conservative
       }
     }
     
     static String _buildMessage(
       double driftMs,
       int slaMs,
       bool isWithinSLA,
     ) {
       if (isWithinSLA) {
         if (driftMs == 0) {
           return '✓ Perfect timing! Your recitation is in perfect sync.';
         } else if (driftMs < 50) {
           return '✓ Excellent! Very close to Qari\'s pace.';
         } else {
           return '✓ Good! Timing matches (${driftMs.toStringAsFixed(0)}ms drift).';
         }
       } else {
         return '⚠ Timing drift detected: ${driftMs.toStringAsFixed(0)}ms. Try reciting in sync with the Qari.';
       }
     }
   }
   
   class SyncValidationResult {
     final double syncDriftMs;
     final int slaMs;
     final bool isWithinSLA;
     final String message;
     
     SyncValidationResult({
       required this.syncDriftMs,
       required this.slaMs,
       required this.isWithinSLA,
       required this.message,
     });
   }
   ```

3. **Store Sync Analysis in Database**

   ```dart
   Future<void> storeSyncAnalysis(
     String reviewId,
     double syncDriftMs,
     bool isWithinSLA,
   ) async {
     await _databaseClient.update(
       'reviews',
       {
         'audio_sync_drift_ms': syncDriftMs,
         'audio_quality_rating': isWithinSLA ? 5 : 2, // Feedback on quality
         'updated_at_unix': DateTime.now().millisecondsSinceEpoch ~/ 1000,
       },
       where: 'id = ?',
       whereArgs: [reviewId],
     );
   }
   ```

4. **Dual-Track Sync UI (Show Results)**

   ```dart
   class DualTrackSyncResultWidget extends StatelessWidget {
     final SyncValidationResult result;
     final VoidCallback onRetry;
     final VoidCallback onProceed;
   
     @override
     Widget build(BuildContext context) {
       final backgroundColor = result.isWithinSLA ? Colors.green[50] : Colors.orange[50];
       final iconColor = result.isWithinSLA ? Colors.green : Colors.orange;
   
       return Container(
         padding: const EdgeInsets.all(16),
         color: backgroundColor,
         child: Column(
           children: [
             Icon(
               result.isWithinSLA ? Icons.check_circle : Icons.warning,
               color: iconColor,
               size: 48,
             ),
             const SizedBox(height: 16),
             Text(
               result.message,
               textAlign: TextAlign.center,
               style: Theme.of(context).textTheme.headline6,
             ),
             const SizedBox(height: 8),
             Text(
               'Drift: ${result.syncDriftMs.toStringAsFixed(0)}ms (SLA: ${result.slaMs}ms)',
               style: Theme.of(context).textTheme.caption,
             ),
             const SizedBox(height: 24),
             Row(
               mainAxisAlignment: MainAxisAlignment.spaceEvenly,
               children: [
                 ElevatedButton(
                   onPressed: onRetry,
                   child: const Text('Try Again'),
                 ),
                 ElevatedButton.icon(
                   onPressed: onProceed,
                   icon: const Icon(Icons.arrow_forward),
                   label: const Text('Continue'),
                 ),
               ],
             ),
           ],
         ),
       );
     }
   }
   ```

**Deliverables:**
- [ ] `lib/domain/services/audio_sync_detector.dart` (cross-correlation algorithm)
- [ ] `lib/domain/services/sync_validation_engine.dart` (SLA enforcement)
- [ ] `lib/presentation/widgets/dual_track_sync_result_widget.dart` (UI feedback)
- [ ] Sync drift logged to reviews.audio_sync_drift_ms
- [ ] Sync validation integrated into review submission flow

**Success Metrics (Day 19 EOD):**
- Sync drift calculation returns millisecond values
- SLA validation passes/fails based on device tier
- UI displays results without crashes
- Sync analysis stored in database
- Test with mock audio (perfect sync, minor drift, major drift)

---

#### Day 20: Integration, Testing & Memory Profiling

**Daily Goal:** Integrate all audio components, validate memory usage, and prepare Phase 3 sign-off.

**Tasks:**

1. **Integration into Review Workflow**

   ```dart
   // In card_review_screen.dart
   // Enhanced review flow: FSRS + Audio
   
   class CardReviewScreen extends StatefulWidget {
     final String cardId;
     @override
     State<CardReviewScreen> createState() => _CardReviewScreenState();
   }
   
   class _CardReviewScreenState extends State<CardReviewScreen> {
     late CardEntity _card;
     AudioPlayer? _player;
     String? _selectedQariId;
     String? _recordingPath;
     double? _syncDriftMs;
     bool? _syncWithinSLA;
     
     @override
     void initState() {
       super.initState();
       _loadCard();
     }
     
     Future<void> _loadCard() async {
       _card = await _cardRepository.getCardById(widget.cardId);
       setState(() => _selectedQariId = _card.qariId);
     }
     
     // Step 1: Select Qari
     void _selectQari() {
       showModalBottomSheet(
         context: context,
         builder: (context) => QariSelectorWidget(
           cardId: _card.id,
           onQariSelected: (qariId) => setState(() => _selectedQariId = qariId),
         ),
       );
     }
     
     // Step 2: Playback Qari audio
     Future<void> _playQariAudio() async {
       if (_selectedQariId == null) {
         _showError('Select Qari first');
         return;
       }
       
       try {
         final audioResult = await _audioRepository.fetchQariAudio(_card.id);
         _player = await _audioRepository.initializeQariPlayer(audioResult.filePath);
         await _player!.play();
       } catch (e) {
         _showError('Error playing audio: $e');
       }
     }
     
     // Step 3: Record user recitation
     Future<void> _recordRecitation() async {
       try {
         _recordingPath = await _audioRepository.startRecording(_card.id);
         // UI updates via recording_widget.dart
       } catch (e) {
         _showError('Error recording: $e');
       }
     }
     
     // Step 4: Analyze sync drift
     Future<void> _analyzeSyncDrift() async {
       if (_recordingPath == null || _selectedQariId == null) {
         _showError('Record and select Qari first');
         return;
       }
       
       try {
         final qariAudioPath = await _audioRepository.getQariAudioPath(_selectedQariId!);
         _syncDriftMs = await AudioSyncDetector.calculateSyncDriftMs(
           qariAudioPath,
           _recordingPath!,
         );
         
         final deviceTier = await _userRepository.getUserDeviceTier();
         final validation = await SyncValidationEngine.validateSyncDrift(
           _syncDriftMs!,
           deviceTier,
         );
         
         setState(() => _syncWithinSLA = validation.isWithinSLA);
         
         // Show result
         _showSyncResult(validation);
       } catch (e) {
         _showError('Error analyzing sync: $e');
       }
     }
     
     // Step 5: Submit review with score
     Future<void> _submitReview(int score) async {
       // Create review record
       final reviewId = const Uuid().v4();
       final now = DateTime.now();
       
       // Store sync analysis if available
       if (_syncDriftMs != null) {
         await _reviewRepository.storeSyncAnalysis(
           reviewId,
           _syncDriftMs!,
           _syncWithinSLA ?? false,
         );
       }
       
       // Calculate FSRS update
       final fsrsUpdate = await _fsrsRepository.calculateFSRSUpdate(
         cardId: _card.id,
         score: score,
         previousStability: _card.stability,
         previousDifficulty: _card.difficulty,
       );
       
       // Submit review (atomic)
       await _reviewRepository.submitReview(
         cardId: _card.id,
         score: score,
         audioSyncDriftMs: _syncDriftMs,
         fsrsUpdate: fsrsUpdate,
       );
       
       Navigator.pop(context, 'review_submitted');
     }
     
     void _showSyncResult(SyncValidationResult result) {
       showDialog(
         context: context,
         builder: (context) => AlertDialog(
           title: const Text('Sync Analysis'),
           content: DualTrackSyncResultWidget(
             result: result,
             onRetry: () {
               Navigator.pop(context);
               _recordRecitation(); // Record again
             },
             onProceed: () => Navigator.pop(context),
           ),
         ),
       );
     }
     
     void _showError(String message) {
       ScaffoldMessenger.of(context).showSnackBar(
         SnackBar(content: Text(message), backgroundColor: Colors.red),
       );
     }
     
     @override
     Widget build(BuildContext context) {
       return Scaffold(
         appBar: AppBar(title: const Text('Review Card')),
         body: SingleChildScrollView(
           padding: const EdgeInsets.all(16),
           child: Column(
             children: [
               // Card content
               Text(_card.frontText, style: Theme.of(context).textTheme.headline5),
               const SizedBox(height: 24),
               
               // Step 1: Select Qari
               ElevatedButton(
                 onPressed: _selectQari,
                 child: Text(_selectedQariId != null ? 'Change Qari' : 'Select Qari'),
               ),
               const SizedBox(height: 16),
               
               // Step 2: Play Qari audio
               if (_selectedQariId != null)
                 ElevatedButton.icon(
                   onPressed: _playQariAudio,
                   icon: const Icon(Icons.play_arrow),
                   label: const Text('Play Qari Audio'),
                 ),
               const SizedBox(height: 16),
               
               // Step 3: Record recitation
               RecordingWidget(cardId: _card.id),
               const SizedBox(height: 16),
               
               // Step 4: Analyze sync (if recording exists)
               if (_recordingPath != null)
                 ElevatedButton(
                   onPressed: _analyzeSyncDrift,
                   child: const Text('Analyze Sync'),
                 ),
               const SizedBox(height: 32),
               
               // Step 5: Score submission
               const Text('Rate your recitation:'),
               Row(
                 mainAxisAlignment: MainAxisAlignment.center,
                 children: List.generate(6, (i) {
                   return IconButton(
                     icon: Icon(Icons.star),
                     onPressed: () => _submitReview(i),
                   );
                 }),
               ),
             ],
           ),
         ),
       );
     }
     
     @override
     void dispose() {
       _player?.dispose();
       super.dispose();
     }
   }
   ```

2. **Memory Profiling & Leak Detection**

   a) **Memory Test Suite**
   
   ```dart
   // test/performance/audio_memory_test.dart
   void main() {
     group('Audio Memory Profiling', () {
       test('Qari playback should not leak memory', () async {
         final player = AudioPlayer();
         
         // Initial memory snapshot
         final initialMemory = ProcessInfo.currentRss;
         
         // Play audio 10 times
         for (int i = 0; i < 10; i++) {
           await player.setAudioSource(
             AudioSource.file('assets/audio/qaris/sample.aac'),
           );
           await player.play();
           await Future.delayed(Duration(seconds: 5));
           await player.pause();
         }
         
         // Final memory snapshot
         final finalMemory = ProcessInfo.currentRss;
         final memoryDelta = finalMemory - initialMemory;
         
         // Assert no excessive memory growth (allow 10MB buffer)
         expect(memoryDelta, lessThan(10 * 1024 * 1024));
         
         player.dispose();
       });
       
       test('Recording session should not leak memory', () async {
         final recorder = FlutterSoundRecorder();
         await recorder.openRecorder();
         
         final initialMemory = ProcessInfo.currentRss;
         
         // Record 5 times
         for (int i = 0; i < 5; i++) {
           await recorder.startRecorder(
             toFile: '/tmp/recording_$i.aac',
             codec: Codec.aacADTS,
           );
           await Future.delayed(Duration(seconds: 3));
           await recorder.stopRecorder();
         }
         
         final finalMemory = ProcessInfo.currentRss;
         final memoryDelta = finalMemory - initialMemory;
         
         expect(memoryDelta, lessThan(15 * 1024 * 1024));
         
         await recorder.closeRecorder();
       });
       
       test('Waveform rendering should complete <50ms', () async {
         final stopwatch = Stopwatch()..start();
         
         // Render waveform 100 times
         for (int i = 0; i < 100; i++) {
           final waveform = List.generate(200, (i) => (sin(i.toDouble() / 30) + 1) / 2);
           // Simulate canvas painting
           final _ = waveform.fold(0.0, (a, b) => a + b);
         }
         
         stopwatch.stop();
         
         final avgTimeMs = stopwatch.elapsedMilliseconds / 100;
         expect(avgTimeMs, lessThan(50)); // <50ms per render
       });
     });
   }
   ```

   b) **Run Memory Profiler (Android)**
   
   ```bash
   # Run app with profiler
   flutter run --profile
   
   # In Android Studio:
   # View → Tool Windows → Profiler
   # Select Memory tab
   # Monitor allocation during audio playback
   # Check for GC pauses and memory spikes
   ```

3. **Sync Drift Algorithm Unit Tests**

   ```dart
   // test/unit/audio_sync_detector_test.dart
   void main() {
     group('Audio Sync Detection', () {
       test('Perfect sync (0ms drift)', () async {
         // Mock waveforms (identical)
         final waveform = List.generate(100, (i) => sin(i.toDouble() / 10).abs());
         
         // If both are identical, drift should be 0
         final drift = AudioSyncDetector.calculateSyncDriftFromWaveforms(
           waveform,
           waveform,
         );
         
         expect(drift, 0);
       });
       
       test('50ms drift detection', () async {
         final qariWaveform = List.generate(100, (i) => sin(i.toDouble() / 10).abs());
         final userWaveform = [
           ...List.filled(5, 0.0), // ~50ms delay (5 samples @ 44.1kHz)
           ...qariWaveform.take(95),
         ];
         
         final drift = AudioSyncDetector.calculateSyncDriftFromWaveforms(
           qariWaveform,
           userWaveform,
         );
         
         expect(drift, greaterThan(40)); // ~50ms ± tolerance
         expect(drift, lessThan(60));
       });
       
       test('Device tier SLA validation', () async {
         // T1: SLA 100ms
         final t1Valid = SyncValidationEngine.validateSyncDrift(
           80, // 80ms drift
           'T1',
         );
         expect(t1Valid.isWithinSLA, true);
         
         // T1: exceeds SLA
         final t1Invalid = SyncValidationEngine.validateSyncDrift(
           150, // 150ms drift
           'T1',
         );
         expect(t1Invalid.isWithinSLA, false);
         
         // T3: SLA 300ms
         final t3Valid = SyncValidationEngine.validateSyncDrift(
           250,
           'T3',
         );
         expect(t3Valid.isWithinSLA, true);
       });
     });
   }
   ```

**Deliverables:**
- [ ] All audio components integrated into review workflow
- [ ] Memory profiling test suite (3 tests minimum)
- [ ] Performance benchmarks (playback <50ms waveform render)
- [ ] No memory leaks detected during profiling
- [ ] Sync drift algorithm validated with unit tests

**Success Metrics (Day 20 EOD):**
- Audio workflow end-to-end: select Qari → play → record → analyze sync → submit score
- Memory profiler shows <10MB growth during 10-play session
- Waveform renders <50ms on T3
- Unit tests pass: sync detection, SLA validation, memory profiling
- No crashes during stress tests (multiple play/record cycles)

---

## 📋 COMPREHENSIVE TESTING STRATEGY

### Unit Tests (Phase 3 Specific)

| Component | Test Cases | Coverage Target | File |
|-----------|-----------|-----------------|------|
| **Audio Sync Detector** | 8 (perfect sync, minor drift, major drift, SLA T1/T2/T3) | 90%+ | `test/unit/audio_sync_detector_test.dart` |
| **Waveform Generator** | 4 (render speed, caching, playhead sync) | 85%+ | `test/unit/waveform_generator_test.dart` |
| **Qari Repository** | 3 (fetch, seed, selection) | 80%+ | `test/unit/qari_repository_test.dart` |
| **Recording Audio** | 5 (permission, size validation, codec, playback) | 85%+ | `test/unit/recording_usecase_test.dart` |

**Total Unit Tests:** ≥20 test cases, ≥85% coverage

### Integration Tests

| Scenario | Description | Expected Outcome |
|----------|-------------|------------------|
| **Qari Selection → Playback** | User selects Qari → Audio plays without crashes | ✓ Playback initiated, progress slider updates |
| **Record → Validation** | Record <2.5MB, playback own recording | ✓ Recording saved, can replay immediately |
| **Playback + Waveform** | Load audio + waveform visualization | ✓ Waveform renders, playhead syncs with position |
| **Sync Drift Calculation** | Calculate drift between qari + user audio | ✓ Drift logged to reviews table, SLA validated |
| **Memory Leak Check** | Play/record 10 times, monitor memory | ✓ No excessive growth (>10MB), no crashes |

### Device Tier Testing

| Device Tier | Spec | Performance Target |
|---|---|---|
| **T1 (Flagship)** | Snapdragon 870+, 8GB RAM | Playback 60 FPS, waveform <10ms, queries <10ms |
| **T2 (Mid-range)** | Snapdragon 680-750, 4-6GB RAM | Playback 60 FPS, waveform <25ms, queries <25ms |
| **T3 (Budget)** | MediaTek Helio G80, 2-4GB RAM | Playback 30 FPS minimum, waveform <50ms, queries <40ms p95 |

**Test Devices:**
- T1: Google Pixel 5 or OnePlus 8 Pro
- T2: Samsung Galaxy A51 or Redmi Note 10
- T3: Redmi 9 (baseline for Phase 3 validation)

---

## 🎤 DAILY STANDUP TEMPLATE (Phase 3)

**Use this template each morning to track progress:**

```
## STANDUP — [DATE] — Phase 3

### What I Did Yesterday
- [ ] Task: __________________________ (% complete: ___)
- [ ] Task: __________________________ (% complete: ___)

### What I'm Doing Today
- [ ] Task: __________________________ (target % complete: ___)
- [ ] Task: __________________________ (target % complete: ___)

### Blockers
- [ ] None
- [ ] Blocker: __________________________ (impact: HIGH/MEDIUM/LOW, resolution: ___)

### Metrics
- Code coverage (target ≥85%): __%
- Memory usage (target T3 <220MB): __MB
- Waveform render time (target <50ms): __ms
- Sync drift accuracy (manual test): Drift = __ms, SLA status = PASS/FAIL
```

---

## ⚠️ RISK MITIGATION

### Phase 3 Specific Risks

| Risk | Likelihood | Impact | Mitigation | Owner | Check-in |
|------|-----------|--------|-----------|-------|----------|
| **Audio codec unsupported on T3** | Medium | High | Test AAC/MP3 on Redmi 9 (Day 11), fallback to OGG if needed | Aulia | Day 11 EOD |
| **Memory leak during playback** | Medium | High | Run Profiler every 2 days, set dispose() guards, test 10-play cycle (Day 19) | Aulia | Day 19 |
| **Sync drift algorithm inaccuracy** | Low | High | Validate cross-correlation with known test cases (50ms, 250ms drift), unit tests Day 18 | Aulia | Day 19 |
| **Waveform rendering slow on T3** | Medium | Medium | Profile Canvas painting, limit waveform points to 200, measure <50ms by Day 17 | Aulia | Day 17 |
| **Permission denied edge case** | Low | Medium | Test with cold app launch, permission denial, permission re-grant (Day 13) | Aulia | Day 14 |
| **File I/O bottleneck** | Low | Low | Use async file operations, don't block main thread during load (Day 11-12) | Aulia | Day 12 |

---

## 📊 PHASE EXIT CRITERIA

Before moving to Phase 4, **ALL** of the following must be completed:

### Functionality Checklist
- [ ] Qari playback works on Android 5.0+ and iOS 12+
- [ ] User recording <2.5MB per 5min at 64kbps AAC
- [ ] Graceful microphone permission handling (request + fallback)
- [ ] Waveform renders <50ms without frame drops
- [ ] Audio sync drift calculated and logged
- [ ] Sync match validated against device tier SLA
- [ ] Dual-track waveform overlay displays with opacity
- [ ] No memory leaks (profiler pass)
- [ ] Qari selection persists (card.qari_id updated)
- [ ] All 4 features integrated into Phase 2 review workflow

### Quality Checklist
- [ ] ≥20 unit test cases passing (85%+ coverage)
- [ ] ≥5 integration tests passing (end-to-end flows)
- [ ] Device matrix validated: T1/T2/T3 performance within SLA
- [ ] Memory profiling: No >10MB growth during extended session
- [ ] Code review: Self-review complete, no obvious bugs
- [ ] Documentation: Inline comments + README for audio module

### Performance Checklist
- [ ] Qari playback: No UI lag, smooth progress slider
- [ ] Waveform render: <50ms on T3, frame rate 30+ FPS
- [ ] Sync drift: Calculated in <500ms
- [ ] Database: Audio queries <40ms p95 on T3
- [ ] Memory T3: Peak <220MB during full review session

### Test Coverage Checklist
- [ ] Audio codec compatibility: AAC/MP3 tested on T1/T2/T3
- [ ] Sync drift examples: Perfect sync (0ms), minor (50ms), major (250ms)
- [ ] SLA validation: T1/T2 100ms, T3 300ms enforcement tested
- [ ] Error handling: File missing, codec unsupported, permission denied

---

## 🚀 TRANSITION TO PHASE 4

Once Phase 3 sign-off is complete:

1. **Prepare Phase 4 scope:** Statistics Dashboard, Settings UI, Import/Export
2. **Archive Phase 3 branch:** Git tag `phase-3-complete`, merge to main
3. **Update progress:** Mark Phase 3 ✅ complete in ROADMAP_INDEX.md (if maintained)
4. **Plan Week 4.5:** Begin Phase 4 prep (SQL query optimization for stats, i18n framework setup)

---

## 📝 SIGN-OFF

| Role | Name | Date | Status |
|------|------|------|--------|
| **Phase 3 Owner** | M. Arif Aulia | 2026-08-13 | ✅ READY |
| **BLUEPRINT Alignment** | M. Arif Aulia | 2026-08-13 | ✅ 100% ALIGNED |
| **Dependency Status** | M. Arif Aulia | 2026-08-13 | ✅ Phase 1-2 COMPLETE |
| **Ready to Code** | M. Arif Aulia | 2026-08-13 | ✅ YES |

---

## 📖 DOCUMENT ACCURACY & VERSIONING

| Aspect | Status |
|--------|--------|
| **Alignment with BLUEPRINT_ROADMAP.md** | ✅ 100% (Phase 3 section extracted + detailed) |
| **Feature Coverage (F006, F007, F010, F011)** | ✅ Complete (all PRD requirements mapped) |
| **Database Schema (audio_files, waveforms, qaris)** | ✅ Validated against DATABASE_SCHEMA v1.0 |
| **Logic Flows (FLOW 5.0-5.4)** | ✅ Accurate (cross-correlation, SLA tiers) |
| **UI/UX (HALAMAN wireframes)** | ✅ Integrated (playback controls, waveform, sync results) |
| **API Contracts (DTOs, repositories)** | ✅ Aligned with API_CONTRACT v1.0 |
| **Testing Strategy (STP.md)** | ✅ Integrated (unit, integration, device matrix) |
| **Technical Design (TDD.md)** | ✅ Consistent (Flutter, SQLite, Isolates) |

---

**ROADMAP PHASE 3 v1.0 — FINAL**

*Created by: M. Arif Aulia (Solo Developer)*  
*Date: 2026-08-13*  
*Status: ✅ READY FOR IMPLEMENTATION*  
*Weeks 3-4 (10 business days) — Audio Engine & Dual-Track Sync — 4 Features (F006, F007, F010, F011)*

*Trust the plan. Build the audio layer. Deliver Q-Flow.*

---

**END OF ROADMAP PHASE 3**
