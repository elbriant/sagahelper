import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:sagahelper/components/dialog_box.dart';
import 'package:sagahelper/components/styled_buttons.dart';
import 'package:sagahelper/components/traslucent_ui.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/models/operator.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';
import 'package:sagahelper/utils/audio_player_manager.dart';
import 'package:sagahelper/utils/extensions.dart';

class VoicePage extends ConsumerStatefulWidget {
  final Operator operator;
  const VoicePage(this.operator, {super.key});

  @override
  ConsumerState<VoicePage> createState() => _VoicePageState();
}

class _VoicePageState extends ConsumerState<VoicePage>
    with WidgetsBindingObserver {
  final AudioPlayerManager manager = AudioPlayerManager();
  int selectedLang = 0;
  final List voicelines = [];
  String selectedVoicelines = '';
  List<String> langs = [];
  List<Map<String, dynamic>> filteredCharWord = [];
  int playingIndex = -1;
  PlayerState? playerState;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _init();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    manager.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      // Release the player's resources when not in use. We use "stop" so that
      // if the app resumes later, it will still remember what position to
      // resume from.
      manager.stop();
    }
  }

  void _init() {
    for (var key in (widget.operator.voiceLangDict['dict'] ??
            widget.operator.voiceLangDict['voiceLangInfoDataDict']
                as Map<String, dynamic>)
        .keys) {
      langs.add(key.toLowerCase());
      if (key == 'JP') selectedLang = langs.indexOf('jp');
    }

    voicelines.add(widget.operator.id);
    for (var skin in widget.operator.skinsList) {
      if (skin["voiceId"] != null) {
        if (voicelines.contains(skin["voiceId"])) continue;
        voicelines.add(skin["voiceId"]);
      }
    }
    selectedVoicelines = voicelines.first;

    filteredCharWord = widget.operator.charWordsList
        .where((charWord) => charWord['wordKey'] == selectedVoicelines)
        .toList();

    manager.player.playerStateStream.listen((state) {
      playerState = state;
    });
  }

  void changeVoiceline(String? voiceline) {
    setState(() {
      selectedVoicelines = voiceline ?? voicelines.first;
      filteredCharWord = widget.operator.charWordsList
          .where((charWord) => charWord['wordKey'] == selectedVoicelines)
          .toList();
    });
    if (manager.player.playing) {
      managerPlay(filteredCharWord[playingIndex - 2]["voiceId"], playingIndex);
    }
  }

  void selectLang(int index) {
    setState(() {
      selectedLang = index;
    });
    if (manager.player.playing) {
      managerPlay(filteredCharWord[playingIndex - 2]["voiceId"], playingIndex);
    }
  }

  void managerPlay(String voiceId, int index) {
    if (playingIndex != index) {
      setState(() {
        playingIndex = index;
      });
    }
    // get link using Sagapi-audio repo
    String voicelang = switch (langs[selectedLang]) {
      'jp' => 'voice',
      'en' => 'voice_en',
      'kr' => 'voice_kr',
      'cn_mandarin' => 'voice_cn',
      'linkage' => 'voice',
      String() => 'voice_custom'
    };

    String opId = selectedVoicelines;

    if (voicelang == 'voice_custom') {
      opId += switch (langs[selectedLang]) {
        'cn_topolect' => '_cn_topolect',
        'ita' => '_ita',
        String() => ''
      };
    }

    String link = '$kVoiceRepo/$voicelang/$opId/$voiceId.mp3'.githubEncode();
    String fallbackJpLink =
        '$kVoiceRepo/voice/$opId/$voiceId.mp3'.githubEncode();

    manager.init(link, fallbackJpLink, ref.read(effectiveIsConnectedProvider));
  }

  String _buildAudioUrl(String voiceId) {
    String voicelang = switch (langs[selectedLang]) {
      'jp' => 'voice',
      'en' => 'voice_en',
      'kr' => 'voice_kr',
      'cn_mandarin' => 'voice_cn',
      'linkage' => 'voice',
      String() => 'voice_custom'
    };

    String opId = selectedVoicelines;
    if (voicelang == 'voice_custom') {
      opId += switch (langs[selectedLang]) {
        'cn_topolect' => '_cn_topolect',
        'ita' => '_ita',
        String() => ''
      };
    }

    return '$kVoiceRepo/$voicelang/$opId/$voiceId.mp3'.githubEncode();
  }

  String _buildAudioFilename(String voiceId) {
    final lang = langs[selectedLang];
    return '${selectedVoicelines}_${lang}_$voiceId.mp3';
  }

  // not proud of this code
  void play(String voiceId, int index) {
    final processingState = playerState?.processingState;
    final playing = playerState?.playing;

    if (playing == true) {
      if (processingState == ProcessingState.loading ||
          processingState == ProcessingState.buffering) {
        // is loading something
        if (index != playingIndex) {
          manager.stop();
          managerPlay(voiceId, index);
        }
      } else if (processingState == ProcessingState.completed) {
        // replay
        managerPlay(voiceId, index);
      } else if (processingState != ProcessingState.completed) {
        // pause
        if (index != playingIndex) {
          managerPlay(voiceId, index);
        } else {
          manager.pause();
        }
      }
    } else {
      if (processingState != ProcessingState.completed) {
        // paused
        if (index != playingIndex) {
          managerPlay(voiceId, index);
        } else {
          manager.play();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final translucent =
        ref.watch(configProvider.select((p) => p.useTranslucentUi));
    final nickname = ref.watch(configProvider.select((p) => p.nickname));

    List<Widget> langsButtons = List.generate(langs.length, (index) {
      String label = switch (langs[index]) {
        'cn_mandarin' => 'CN',
        'cn_topolect' => 'CN',
        'linkage' => 'CUSTOM',
        String() => langs[index].toUpperCase()
      };

      String? sublabel = switch (langs[index]) {
        'cn_mandarin' => 'Mandarin',
        'cn_topolect' => 'Topolect',
        String() => null
      };

      String va = ((widget.operator.voiceLangDict['dict'] ??
                  widget.operator.voiceLangDict['voiceLangInfoDataDict']
                      as Map<String, dynamic>)[langs[index].toUpperCase()]
              ["cvName"] as List)
          .join(', ');

      return StyledLangButton(
        label: label,
        sublabel: sublabel,
        vaName: va,
        selected: index == selectedLang,
        onTap: () {
          selectLang(index);
        },
      );
    });

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        flexibleSpace: ConditionalTranslucentWidget(
          conditional: translucent,
          child: FlexibleSpaceBar(
            title: Text(widget.operator.name),
            titlePadding: const EdgeInsets.only(
              left: 72.0,
              bottom: 16.0,
              right: 32.0,
            ),
          ),
        ),
        backgroundColor: Theme.of(context)
            .colorScheme
            .surfaceContainer
            .withValues(alpha: translucent ? 0.5 : 1),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        child: SafeArea(
          // Fase R8 (responsive-ui.md): la lista de voicelines se acota a 900
          // en ventanas anchas en vez de estirarse a ancho completo. En
          // compact el tope no se alcanza ⇒ layout idéntico (paridad P5).
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: SizedBox(
                width: double.maxFinite,
                child: Column(
                  children: List.generate(filteredCharWord.length + 2, (index) {
              if (index == 0) {
                return Card.filled(
                  margin: const EdgeInsets.symmetric(
                    vertical: 18.0,
                    horizontal: 24.0,
                  ),
                  child: Container(
                    width: double.maxFinite,
                    padding: const EdgeInsets.all(5.0),
                    margin: const EdgeInsets.symmetric(
                      vertical: 12.0,
                      horizontal: 6.0,
                    ),
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.spaceEvenly,
                      runSpacing: 10.0,
                      spacing: 6.0,
                      children: langsButtons,
                    ),
                  ),
                );
              } else if (index == 1) {
                // voicelines
                if (voicelines.length > 1) {
                  return Card.filled(
                    margin: const EdgeInsets.symmetric(
                      vertical: 18.0,
                      horizontal: 24.0,
                    ),
                    child: Container(
                      width: double.maxFinite,
                      padding: const EdgeInsets.all(5.0),
                      margin: const EdgeInsets.symmetric(
                        vertical: 12.0,
                        horizontal: 6.0,
                      ),
                      child: DropdownMenu(
                        initialSelection: selectedVoicelines,
                        label: const Text('Voicelines'),
                        leadingIcon: Icon(
                          Icons.record_voice_over_rounded,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        width: double.maxFinite,
                        onSelected: changeVoiceline,
                        dropdownMenuEntries:
                            voicelines.map<DropdownMenuEntry<String>>((name) {
                          return DropdownMenuEntry<String>(
                            value: name,
                            label: name,
                          );
                        }).toList(),
                      ),
                    ),
                  );
                } else {
                  return const SizedBox();
                }
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(24.0, 0, 24.0, 12.0),
                child: AudioDialogBox(
                  title: filteredCharWord[index - 2]['voiceTitle'],
                  body: (filteredCharWord[index - 2]['voiceText'] as String)
                      .nicknameParser(nickname: nickname),
                  isPlaying: playingIndex == index,
                  manager: manager,
                  audioUrl:
                      _buildAudioUrl(filteredCharWord[index - 2]["voiceId"]),
                  audioFilename: _buildAudioFilename(
                    filteredCharWord[index - 2]["voiceId"],
                  ),
                  fun: () {
                    play(filteredCharWord[index - 2]["voiceId"], index);
                  },
                ),
              );
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
