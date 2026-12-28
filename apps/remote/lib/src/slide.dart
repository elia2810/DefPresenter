import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Ciò che dice la slide in proiezione. Il tema arriva dal PC con lo stato.
SlideContent contentOf(LiveItem? live) => live == null
    ? SlideContent.empty
    : SlideContent(
        text: live.slide.text,
        label: live.slide.label,
        reference: live.slide.reference,
        title: live.title,
        author: live.subtitle,
        index: live.index,
        total: live.slides.length,
      );

SlideTheme themeOf(LiveState? state) =>
    SlideTheme.parse(state?.style) ?? SlideTheme.classic;
