import 'dart:async';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:hatucampushub/data/chaoxing/chaoxing_repository.dart';
import 'package:hatucampushub/data/homework/homework_plugin.dart';
import 'package:hatucampushub/data/homework/plugins/chaoxing_plugin.dart';
import 'package:hatucampushub/ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

const double homeworkCoverSlotSize = AppCorner.xl * 2;

class HomeworkCoverPlaceholder extends StatelessWidget {
  const HomeworkCoverPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return SizedBox.square(
      dimension: homeworkCoverSlotSize,
      child: ClipPath.shape(
        shape: AppShape.sm,
        child: ColoredBox(
          color: context.raisedSurfaceLevel.colorOf(colorScheme),
          child: Center(
            child: GlyphIcon(
              AppGlyphs.photos,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

class HomeworkCover extends StatefulWidget {
  const HomeworkCover({
    super.key,
    this.provider,
    this.repository,
    required this.url,
  }) : assert(
         provider != null || repository != null,
         'Either provider or repository must be provided.',
       );

  final HomeworkCoverProvider? provider;
  final ChaoxingRepository? repository;
  final String url;

  @override
  State<HomeworkCover> createState() => _HomeworkCoverState();
}

class _HomeworkCoverState extends State<HomeworkCover> {
  CancelToken? _request;
  ui.Image? _image;
  int? _targetWidth;
  late HomeworkCoverProvider _coverProvider;

  HomeworkCoverProvider _resolveProvider() =>
      widget.provider ?? ChaoxingCoverAdapter(widget.repository!);

  @override
  void initState() {
    super.initState();
    _coverProvider = _resolveProvider();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextWidth =
        (AppCorner.xl * 2 * MediaQuery.devicePixelRatioOf(context)).ceil();
    if (_targetWidth != nextWidth) {
      _targetWidth = nextWidth;
      _release();
      _load(nextWidth);
    }
  }

  @override
  void didUpdateWidget(HomeworkCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.url != oldWidget.url ||
        widget.provider != oldWidget.provider ||
        widget.repository != oldWidget.repository) {
      _coverProvider = _resolveProvider();
      _release();
      if (_targetWidth case final width?) {
        _load(width);
      }
    }
  }

  void _load(int targetWidth) {
    if (widget.url.isEmpty) return;
    final cached = _coverProvider.peekCover(
      widget.url,
      targetWidth: targetWidth,
    );
    if (cached != null) {
      _image = cached;
      return;
    }
    final request = _request = CancelToken();
    unawaited(_readImage(request, targetWidth));
  }

  Future<void> _readImage(CancelToken request, int targetWidth) async {
    final ui.Image? image;
    try {
      image = await _coverProvider.cover(
        widget.url,
        request,
        targetWidth: targetWidth,
      );
    } on Object {
      return;
    }
    if (image != null && (image.width <= 0 || image.height <= 0)) {
      image.dispose();
      return;
    }
    if (!mounted || request.isCancelled) {
      image?.dispose();
      return;
    }
    setState(() => _image = image);
  }

  void _release() {
    _request?.cancel();
    _image?.dispose();
    _image = null;
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    if (image == null) return const HomeworkCoverPlaceholder();
    return SizedBox.square(
      dimension: homeworkCoverSlotSize,
      child: ClipPath.shape(
        shape: AppShape.sm,
        child: RawImage(image: image, fit: BoxFit.cover),
      ),
    );
  }
}
