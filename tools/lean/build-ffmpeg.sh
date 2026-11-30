#!/usr/bin/env bash
# Decoder-only static FFmpeg for HML Player's lean build.
# Keeps what a *player* needs (demuxers, decoders, parsers, GPU decoding,
# network protocols, a few filters) and drops encoders/muxers/devices.
# Run inside MSYS2 UCRT64:  MSYSTEM=UCRT64 bash -l tools/lean/build-ffmpeg.sh
set -euo pipefail

DEPS="${HML_DEPS:-/opt/hml-deps}"
VER="${FFMPEG_VER:-9.1}"
SRC="$DEPS/src/ffmpeg-$VER"
BUILD="$DEPS/build/ffmpeg"
PREFIX="$DEPS/prefix"

join() { local IFS=,; echo "$*"; }

VIDEO_DEC=(h264 hevc vvc av1 libdav1d vp8 vp9 mpeg1video mpeg2video mpeg4 h263 h263p
           msmpeg4v1 msmpeg4v2 msmpeg4v3 wmv1 wmv2 wmv3 wmv3image vc1 vc1image flv
           vp6 vp6a vp6f theora prores dnxhd mjpeg mjpegb png apng bmp gif webp tiff
           rv10 rv20 rv30 rv40 svq1 svq3 huffyuv ffvhuff ffv1 utvideo hap rawvideo
           cinepak indeo3 indeo4 indeo5 dvvideo h261 vp7 qtrle mpegvideo)
AUDIO_DEC=(aac aac_fixed aac_latm ac3 ac3_fixed eac3 dca truehd mlp mp1 mp1float mp2
           mp2float mp3 mp3float mp3adu mp3adufloat flac alac opus vorbis wmav1 wmav2
           wmapro wmalossless wmavoice ape wavpack tta tak cook atrac3 atrac3p ra_144
           ra_288 sipr amrnb amrwb gsm gsm_ms speex qdm2 dsd_lsbf dsd_msbf dsd_lsbf_planar
           dsd_msbf_planar mace3 mace6 shorten als
           pcm_alaw pcm_mulaw pcm_s8 pcm_u8 pcm_s16le pcm_s16be pcm_u16le pcm_u16be
           pcm_s24le pcm_s24be pcm_s32le pcm_s32be pcm_f32le pcm_f32be pcm_f64le pcm_f64be
           pcm_s16le_planar pcm_s24daud pcm_bluray pcm_dvd pcm_lxf
           adpcm_ima_wav adpcm_ima_qt adpcm_ms adpcm_g722 adpcm_g726 adpcm_swf adpcm_yamaha)
SUB_DEC=(ass ssa srt subrip webvtt movtext dvdsub dvbsub pgssub text
         microdvd sami realtext subviewer subviewer1 jacosub mpl2 pjs vplayer stl
         ccaption xsub)
DEMUXERS=(matroska mov avi mpegts mpegtsraw mpegps mpegvideo flv live_flv asf ogg
          wav w64 aiff caf mp3 aac ac3 eac3 dts dtshd truehd mlp flac ape wv tta tak
          h264 hevc vvc m4v h261 h263 ivf obu rm nut mxf dv yuv4mpegpipe vc1 vc1t
          rawvideo amr amrnb amrwb gsm mjpeg mpjpeg image2 image2pipe gif apng image_webp_pipe
          image_png_pipe image_jpeg_pipe image_bmp_pipe
          srt ass webvtt microdvd sami realtext subviewer subviewer1 jacosub mpl2 pjs
          vplayer stl lrc concat hls rtsp rtp sdp data dsf iff loas xwma)
PARSERS=(h264 hevc vvc av1 vp8 vp9 mpegvideo mpeg4video h261 h263 vc1 mjpeg png gif
         webp bmp mpegaudio aac aac_latm ac3 dca mlp flac opus vorbis gsm amr cook
         dvdsub dvbsub dvd_nav dirac)
PROTOCOLS=(file pipe data http https httpproxy tls tcp udp rtp rtmp rtmps rtmpt
           crypto concat subfile)
HWACCELS=(h264_d3d11va h264_d3d11va2 h264_dxva2 hevc_d3d11va hevc_d3d11va2 hevc_dxva2
          vp9_d3d11va vp9_d3d11va2 vp9_dxva2 av1_d3d11va av1_d3d11va2 av1_dxva2
          mpeg2_d3d11va mpeg2_d3d11va2 mpeg2_dxva2 vc1_d3d11va vc1_d3d11va2 vc1_dxva2
          wmv3_d3d11va wmv3_d3d11va2 wmv3_dxva2)
# Filters mpv uses internally + the ones HML's UI turns on (EQ, mirror, deinterlace).
# (buffer/buffersink sources and sinks are always built into libavfilter.)
FILTERS=(format aformat null anull scale
         aresample equalizer hflip vflip bwdif yadif crop pad setpts asetpts transpose)
ENCODERS=(png mjpeg)   # screenshots
BSFS=(h264_mp4toannexb hevc_mp4toannexb aac_adtstoasc vp9_superframe_split
      av1_frame_split extract_extradata null)

mkdir -p "$BUILD" "$PREFIX"
cd "$BUILD"

"$SRC/configure" \
    --prefix="$PREFIX" \
    --pkg-config-flags=--static \
    --enable-static --disable-shared \
    --disable-programs --disable-doc --disable-debug \
    --disable-everything \
    --disable-autodetect \
    --enable-avdevice --disable-indevs --disable-outdevs \
    --enable-swscale --enable-swresample --enable-avfilter \
    --enable-network --enable-schannel \
    --enable-zlib --enable-bzlib --enable-iconv --enable-libdav1d \
    --enable-d3d11va --enable-dxva2 \
    --enable-decoder="$(join "${VIDEO_DEC[@]}" "${AUDIO_DEC[@]}" "${SUB_DEC[@]}")" \
    --enable-demuxer="$(join "${DEMUXERS[@]}")" \
    --enable-parser="$(join "${PARSERS[@]}")" \
    --enable-protocol="$(join "${PROTOCOLS[@]}")" \
    --enable-hwaccel="$(join "${HWACCELS[@]}")" \
    --enable-filter="$(join "${FILTERS[@]}")" \
    --enable-encoder="$(join "${ENCODERS[@]}")" \
    --enable-bsf="$(join "${BSFS[@]}")" \
    --extra-cflags="-O2" \
    --extra-ldflags="-static-libgcc"

make -j"$(nproc)"
make install
echo "FFmpeg $VER installed to $PREFIX"
