# ivr-audio-india

Turn any recording into the file an Indian IVR or PBX accepts: Exotel, MyOperator, Asterisk and FreePBX, or any SIP trunk on G.711. It's one bash script around ffmpeg. It converts the file, reads the result back with ffprobe and tells you whether it fits.

```console
$ ivr-audio exotel "Welcome Message.mp3"
ok    ./ivr-exotel/Welcome-Message.wav  (pcm_s16le, 8000 Hz, 1 ch, 2.0 s, 33 KB)

$ ivr-audio check asterisk "Welcome Message.mp3"
FAIL  Welcome Message.mp3: extension .mp3, wants .wav; encoding mp3, wants pcm_s16le; 48000 Hz, wants 8000 Hz; 2 channels, wants mono
```

Most refused uploads are a 44.1 kHz or 48 kHz stereo file, a phone's `.m4a` voice memo, or a WAV that isn't plain 16-bit PCM.

Just one file, and no terminal? The [IVR audio converter](https://voice.miraiminds.co/tools/ivr-audio-converter) does the same checks and the WAV/G.711 conversions in your browser, without uploading the file (no MP3 there).

[![The browser converter checking an MP3 against Exotel, MyOperator and Asterisk, trimming its silence and making eight phone files](docs/browser-converter.png)](https://voice.miraiminds.co/tools/ivr-audio-converter)

## Install

You need ffmpeg (`brew install ffmpeg` on a Mac, `sudo apt install ffmpeg` on Debian or Ubuntu).

```sh
curl -fsSLO https://raw.githubusercontent.com/MiraiMinds/ivr-audio-india/main/ivr-audio
chmod +x ivr-audio
sudo mv ivr-audio /usr/local/bin/
```

It runs with the bash that ships on macOS (3.2) and on Linux.

## Use

```sh
ivr-audio exotel greeting.mp3                     # writes ./ivr-exotel/greeting.wav
ivr-audio myoperator welcome.m4a holiday.wav -o upload/
ivr-audio asterisk menu.mp3 -o /var/lib/asterisk/sounds/custom/
ivr-audio check asterisk /var/lib/asterisk/sounds/custom/*.wav
ivr-audio presets
```

- Output files keep the input's name, with spaces turned into hyphens, and take the preset's extension.
- Each converted file is checked on the spot. `check` exits 1 if any file doesn't fit, so you can use it in a deploy script.
- `--normalize` also brings loudness to -16 LUFS (EBU R128). That is our choice for phone prompts, not a rule of any platform, so it's off by default.
- Metadata is stripped and the WAV header is written plain (RIFF, fmt, data, with no LIST chunk), which the strictest readers prefer.

## Presets

| Preset | Makes | Checks | What the platform's own pages say |
|---|---|---|---|
| `exotel` | WAV, 8 kHz, mono, 16-bit PCM | format, rate, channels, under 2 MB | WAV or MP3, 8 kHz, mono, 16-bit; the Greeting applet takes files under 2 MB [1][2][3] |
| `myoperator` | MP3, 44.1 kHz, mono, 128 kbps | format, rate, channels, bit rate, up to 5 MB | IVR sounds are .mp3 only, up to 5 MB; 44.1 kHz, mono, 128 kbps or less [4][5][6] |
| `asterisk` | WAV, 8 kHz, mono, 16-bit PCM, lowercase `.wav` | format, rate, channels, extension | The WAV reader takes 16-bit PCM mono at 8 kHz; `.WAV` in capitals is read as GSM [7][8][9] |
| `asterisk16` | WAV, 16 kHz, mono, 16-bit PCM, `.wav16` | format, rate, channels, extension | 16 kHz WAV is read from the `.wav16` extension [7] |
| `asterisk-alaw` | raw G.711 A-law, 8 kHz, `.alaw` | extension (raw files have no header) | Played as is on calls using A-law [9][10] |
| `asterisk-ulaw` | raw G.711 μ-law, 8 kHz, `.ulaw` | extension (raw files have no header) | Played as is on calls using μ-law [9][10] |
| `asterisk-sln` | raw signed linear (16-bit), 8 kHz, `.sln` | extension (raw files have no header) | Asterisk reads raw 16-bit signed linear files; 8 kHz is `.sln` [9] |
| `asterisk-sln16` | raw signed linear (16-bit), 16 kHz, `.sln16` | extension (raw files have no header) | 16 kHz signed linear is `.sln16` [9] |
| `g711-alaw` | WAV holding G.711 A-law (PCMA), 8 kHz | format, rate, channels | For a PBX or SIP line that asks for A-law WAV [11] |
| `g711-ulaw` | WAV holding G.711 μ-law (PCMU), 8 kHz | format, rate, channels | For a PBX or SIP line that asks for μ-law WAV [11] |

A few things to know:
- Exotel's newer developer docs allow 5 MB [3]. We check the stricter 2 MB, which is about 2 minutes at 16,000 bytes a second. The same docs suggest keeping a greeting under 30 seconds.
- MyOperator's Audio Library allows 10 MB, and its music on hold fails over 2 MB [12][13].
- FreePBX's System Recordings module converts most uploads itself [14]. Use the `asterisk` preset when you copy files to the server directly.
- Platform pages were read on 30 November 2026. They change, so open them if an upload is refused. A pull request with a newer page is welcome.

Machine-readable specs live in [`presets.json`](presets.json).

## Without the script

These are the same conversions as plain ffmpeg commands:

```sh
# Exotel, Asterisk (8 kHz, mono, 16-bit PCM WAV)
ffmpeg -i greeting.mp3 -ar 8000 -ac 1 -c:a pcm_s16le greeting.wav
# MyOperator (MP3, 44.1 kHz, mono, 128 kbps)
ffmpeg -i greeting.wav -ar 44100 -ac 1 -c:a libmp3lame -b:a 128k greeting.mp3
# Asterisk raw G.711
ffmpeg -i prompt.wav -ar 8000 -ac 1 -f alaw prompt.alaw
ffmpeg -i prompt.wav -ar 8000 -ac 1 -f mulaw prompt.ulaw
```

## Make the greeting itself

If you don't have a recording yet, the [free IVR voice generator](https://voice.miraiminds.co/tools/ivr-voice-generator) speaks your text in Hindi, Hinglish, English and seven more Indian languages. It downloads the 8 kHz WAV, the A-law and μ-law WAVs and the MP3 described here.

The same rules are explained, with the errors each platform shows, in these guides:
- [Exotel IVR audio format](https://voice.miraiminds.co/guides/exotel-ivr-audio-format)
- [MyOperator IVR audio format](https://voice.miraiminds.co/guides/myoperator-ivr-audio-format)
- [Asterisk and FreePBX: the 8 kHz WAV](https://voice.miraiminds.co/guides/asterisk-freepbx-8khz-wav)

## Tests

```sh
bash tests/run.sh
```

The tests make stereo 44.1 kHz MP3, 48 kHz `.m4a` and stereo WAV inputs, plus a file with a space in its name. They convert every input to every preset and read each output back with ffprobe: encoding, rate, channels, a plain WAV header and raw G.711 byte counts. They also check that unconverted files and files over a size limit are refused. CI runs the tests on Ubuntu and macOS.

## Sources

1. Exotel support: playing an audio message (WAV or MP3, 8 kHz mono, 16-bit). https://support.exotel.com/support/solutions/articles/84548-i-intend-to-play-a-dynamic-audio-message-to-my-caller-how-do-i-do-it-
2. Exotel support: Greeting applet (under 2 MB). https://support.exotel.com/support/solutions/articles/3000100184-greeting-applet
3. Exotel developer docs: Greeting messages (WAV, 8000 Hz, mono, 16-bit, 5 MB). https://developer.exotel.com/docs/call-support/call-features/greeting-message
4. MyOperator help: upload or replace IVR sound files (.mp3, up to 5 MB). https://support.myoperator.com/portal/en/kb/articles/how-can-i-add-or-edit-sounds-in-my-ivr
5. MyOperator help: test if your IVR is working (MP3, 5 MB, 44.1 kHz). https://support.myoperator.com/portal/en/kb/articles/how-can-i-test-if-my-ivr-is-working
6. MyOperator help: the wrong IVR is playing (MP3 mono, 128 kbps or less). https://support.myoperator.com/portal/en/kb/articles/what-should-i-do-when-wrong-ivr-is-playing-on-my-service-number-24-8-2025
7. Asterisk source: formats/format_wav.c. https://github.com/asterisk/asterisk/blob/master/formats/format_wav.c
8. Asterisk source: formats/format_wav_gsm.c. https://github.com/asterisk/asterisk/blob/master/formats/format_wav_gsm.c
9. Asterisk documentation: audio and video capabilities. https://docs.asterisk.org/Operation/Asterisk-Audio-and-Video-Capabilities/
10. Wazo administration guide: sound files. https://wazo-platform.org/uc-doc/administration/sound_files/
11. ITU-T G.711. https://www.itu.int/rec/T-REC-G.711
12. MyOperator help: the Audio Library (.mp3 up to 10 MB). https://support.myoperator.com/portal/en/kb/articles/what-is-the-sound-library
13. MyOperator help: music on hold (fails over 2 MB). https://support.myoperator.com/portal/en/kb/articles/what-is-music-on-hold-23-8-2025
14. Sangoma: FreePBX System Recordings module user guide. https://sangomakb.atlassian.net/wiki/spaces/PG/pages/20578785/PBX+GUI+-+System+Recordings+Module+User+Guide

## Licence

MIT. Made by [Mirai Minds](https://voice.miraiminds.co), who build Voice Infra, AI calling agents for Indian businesses. Also from us: [india-ai-calling-prices](https://github.com/MiraiMinds/india-ai-calling-prices) and [awesome-voice-ai-india](https://github.com/MiraiMinds/awesome-voice-ai-india).
