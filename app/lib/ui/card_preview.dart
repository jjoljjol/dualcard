import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/card_profile.dart';
import '../core/design_preset.dart';
import '../core/logo_image.dart';
import 'card_style.dart';

/// 명함 로고 data URL → 바이트 캐시.
///
/// 목록을 스크롤할 때 같은 로고를 매번 base64에서 다시 풀지 않는다.
/// 같은 바이트 배열을 돌려주므로 Flutter 이미지 캐시도 그대로 재사용된다.
class LogoBytesCache {
  LogoBytesCache._();

  /// 기억하는 로고 수. 목록에 보이는 만큼만 남긴다.
  static const int maxEntries = 32;

  static final Map<String, Uint8List> _cache = <String, Uint8List>{};

  /// 카드에 그릴 로고 바이트. 로고가 없으면 null.
  ///
  /// 링크에 싣는 작은 미리보기(`logoThumb`)를 먼저 쓰고, 없으면 기기 보관본을 쓴다.
  static Uint8List? bytesFor(CardProfile profile) {
    final dataUrl = profile.logoThumb.isNotEmpty
        ? profile.logoThumb
        : profile.logoImage;
    if (dataUrl.isEmpty) return null;
    final cached = _cache[dataUrl];
    if (cached != null) {
      // 최근에 쓴 값을 뒤로 보낸다(LRU).
      _cache.remove(dataUrl);
      _cache[dataUrl] = cached;
      return cached;
    }
    final bytes = decodeDataUrl(dataUrl);
    if (bytes == null) return null;
    _cache[dataUrl] = bytes;
    while (_cache.length > maxEntries) {
      _cache.remove(_cache.keys.first);
    }
    return bytes;
  }

  /// 테스트·진단용. 지금 캐시에 있는 로고 수.
  static int get length => _cache.length;

  static void clear() => _cache.clear();
}

/// 명함 한 장의 축소판. 실제 명함 비율(91 × 55mm)을 지킨다.
///
/// 목록 카드와 미리보기가 같은 위젯을 쓴다. 그래서 화면마다 카드 모양이 달라지지 않는다.
/// 저장된 디자인(`designPreset`·`designAccent`·`designAccent2`·`designAlign`)이 있으면
/// 그 배경·글자색·정렬을 그대로 쓰고, 없으면 지금까지의 기본 카드 값을 쓴다.
/// 글자가 넘치면 말줄임으로 자르되 이름은 항상 맨 위에 남긴다.
class CardPreview extends StatelessWidget {
  const CardPreview({super.key, required this.profile, required this.width});

  final CardProfile profile;

  /// 카드의 실제 폭. 높이는 91:55 비율로 정해진다.
  final double width;

  @override
  Widget build(BuildContext context) {
    final scale = CardStyle.scaleFor(width == 0 ? CardStyle.referenceWidth : width);
    final design = DesignPresets.forProfile(profile);
    final lineColor = Color.lerp(design.inkColor, Colors.white, 0.86)!;
    final cross =
        design.isCentered ? CrossAxisAlignment.center : CrossAxisAlignment.start;
    final textAlign = design.isCentered ? TextAlign.center : TextAlign.left;
    final fontFamily = design.font == 'serif' ? 'serif' : null;
    final logo = LogoBytesCache.bytesFor(profile);
    final contacts = <String>[
      profile.phone,
      profile.email,
    ].where((String v) => v.isNotEmpty).join('  ·  ');

    return SizedBox(
      width: width,
      child: AspectRatio(
        aspectRatio: CardStyle.aspectRatio,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: design.backgroundColor,
            border: Border.all(color: lineColor),
            borderRadius: BorderRadius.circular(CardStyle.radius * scale),
          ),
          padding: EdgeInsets.all(CardStyle.padding * scale),
          child: Column(
            crossAxisAlignment: cross,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(
                child: Column(
                  crossAxisAlignment: cross,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (logo != null)
                      Padding(
                        padding: EdgeInsets.only(bottom: 4 * scale),
                        child: Image.memory(
                          logo,
                          height: CardStyle.logoMaxHeight * scale,
                          fit: BoxFit.contain,
                          alignment: design.isCentered
                              ? Alignment.center
                              : Alignment.centerLeft,
                          // 디코딩 크기를 제한해 목록 스크롤에서 메모리를 아낀다.
                          cacheWidth: (CardStyle.logoMaxHeight * scale * 3)
                              .round()
                              .clamp(24, 480),
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => const SizedBox.shrink(),
                        ),
                      ),
                    Text(
                      profile.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      softWrap: false,
                      textAlign: textAlign,
                      style: TextStyle(
                        fontSize: CardStyle.nameSize * scale,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        fontFamily: fontFamily,
                        color: design.inkColor,
                      ),
                    ),
                    if (profile.englishName.isNotEmpty)
                      Text(
                        profile.englishName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        textAlign: textAlign,
                        style: TextStyle(
                          fontSize: CardStyle.englishSize * scale,
                          height: 1.2,
                          fontFamily: fontFamily,
                          color: design.mutedColor,
                        ),
                      ),
                    if (profile.roleLine.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(top: 2 * scale),
                        child: Text(
                          profile.roleLine,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          softWrap: false,
                          textAlign: textAlign,
                          style: TextStyle(
                            fontSize: CardStyle.roleSize * scale,
                            height: 1.3,
                            fontFamily: fontFamily,
                            color: design.inkColor,
                          ),
                        ),
                      ),
                    if (profile.intro.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(top: 2 * scale),
                        child: Text(
                          profile.intro,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          softWrap: false,
                          textAlign: textAlign,
                          style: TextStyle(
                            fontSize: CardStyle.introSize * scale,
                            height: 1.3,
                            fontFamily: fontFamily,
                            color: design.mutedColor,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (contacts.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.only(top: 3 * scale),
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: lineColor, width: 1),
                    ),
                  ),
                  child: Text(
                    contacts,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    softWrap: false,
                    textAlign: textAlign,
                    style: TextStyle(
                      fontSize: CardStyle.contactSize * scale,
                      height: 1.3,
                      fontFamily: fontFamily,
                      color: design.accentColor,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 목록이 비었을 때의 안내.
class EmptyCardsNotice extends StatelessWidget {
  const EmptyCardsNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: CardStyle.surface,
        border: Border.all(color: CardStyle.line),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: <Widget>[
          const Icon(Icons.badge_outlined, color: CardStyle.muted),
          const SizedBox(height: 8),
          Text('아직 명함이 없습니다.', style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            '아래 「명함 추가」를 눌러 첫 명함을 만드세요. 명함은 이 기기에만 저장됩니다.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(height: 1.5),
          ),
        ],
      ),
    );
  }
}
