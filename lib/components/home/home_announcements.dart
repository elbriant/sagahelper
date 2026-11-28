import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_view/photo_view.dart';
import 'package:sagahelper/components/home/home_title.dart';
import 'package:sagahelper/core/sanitized_network_image.dart';
import 'package:sagahelper/models/bulletin.dart';
import 'package:sagahelper/providers/bulletin_provider.dart';
import 'package:sagahelper/utils/misc.dart';
import 'package:webview_flutter/webview_flutter.dart';

bool get _canUseWebView => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

class HomeAnnouncements extends ConsumerWidget {
  const HomeAnnouncements({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bulletinAsync = ref.watch(bulletinProvider);

    return bulletinAsync.when(
      loading: () => const _AnnouncementsLoading(),
      error: (_, __) => const SizedBox.shrink(),
      data: (meta) {
        if (meta == null) return const SizedBox.shrink();

        final bulletins = meta.filteredList;

        if (bulletins.isEmpty) return const SizedBox.shrink();

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const HomeTitle(label: 'News'),
            const SizedBox(height: 8.0),
            ...bulletins.map((b) {
              final hasWebLink =
                  b.jumpLink.isNotEmpty && b.isJumpLinkWeb;

              if (b.hasBannerImage) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8.0),
                  child: _ImageBulletinCard(
                    bulletin: b,
                    imageUrl: b.bannerImageUrl,
                    onTap: hasWebLink
                        ? () => _openLink(context, b.jumpLink, b.title)
                        : () => _openImageViewer(
                            context,
                            b.bannerImageUrl,
                            b.title,
                          ),
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: _ContentBulletinCard(
                  bulletin: b,
                  onTap: () => _openContent(context, b),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  void _openImageViewer(BuildContext context, String imageUrl, String title) {
    Navigator.of(context).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _ImageViewerPage(imageUrl: imageUrl, title: title),
      ),
    );
  }

  void _openLink(BuildContext context, String url, String title) {
    if (_canUseWebView) {
      Navigator.of(context).push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => _WebViewPage(url: url, title: title),
        ),
      );
    } else {
      openUrl(url);
    }
  }

  void _openContent(BuildContext context, Bulletin bulletin) {
    if (bulletin.jumpLink.isNotEmpty && bulletin.isJumpLinkWeb) {
      _openLink(context, bulletin.jumpLink, bulletin.title);
    } else if (bulletin.jumpLink.isNotEmpty && _canUseWebView) {
      _openLink(context, bulletin.jumpLink, bulletin.title);
    } else if (bulletin.content.isNotEmpty && _canUseWebView) {
      Navigator.of(context).push(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => _WebViewContentPage(
            htmlContent: bulletin.content,
            title: bulletin.title,
          ),
        ),
      );
    } else if (bulletin.content.isNotEmpty) {
      final dataUri = Uri.dataFromString(
        bulletin.content,
        mimeType: 'text/html',
        encoding: utf8,
      );
      openUrl(dataUri.toString());
    } else if (bulletin.bannerImageUrl.isNotEmpty) {
      _openImageViewer(context, bulletin.bannerImageUrl, bulletin.title);
    }
  }
}

class _ImageViewerPage extends StatelessWidget {
  const _ImageViewerPage({required this.imageUrl, required this.title});

  final String imageUrl;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        backgroundColor: Theme.of(context).colorScheme.surface,
      ),
      body: PhotoView(
        imageProvider:
            kIsWeb ? NetworkImage(imageUrl) : SanitizedNetworkImage(imageUrl),
        backgroundDecoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
        ),
        minScale: PhotoViewComputedScale.contained / 2,
        maxScale: PhotoViewComputedScale.covered * 3,
        enablePanAlways: true,
      ),
    );
  }
}

class _WebViewPage extends StatefulWidget {
  const _WebViewPage({required this.url, required this.title});

  final String url;
  final String title;

  @override
  State<_WebViewPage> createState() => _WebViewPageState();
}

class _WebViewPageState extends State<_WebViewPage> {
  late final WebViewController _controller;
  bool _isLoading = true;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoading = true);
          },
          onProgress: (progress) {
            if (mounted) setState(() => _progress = progress / 100);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        bottom: _isLoading
            ? PreferredSize(
                preferredSize: const Size.fromHeight(2),
                child: LinearProgressIndicator(
                  value: _progress,
                  backgroundColor: Colors.transparent,
                ),
              )
            : null,
      ),
      body: WebViewWidget(controller: _controller),
    );
  }
}

class _WebViewContentPage extends StatefulWidget {
  const _WebViewContentPage({required this.htmlContent, required this.title});

  final String htmlContent;
  final String title;

  @override
  State<_WebViewContentPage> createState() => _WebViewContentPageState();
}

class _WebViewContentPageState extends State<_WebViewContentPage> {
  late final WebViewController _controller;
  bool _isLoading = true;
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoading = true);
          },
          onProgress: (progress) {
            if (mounted) setState(() => _progress = progress / 100);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _isLoading = false);
          },
        ),
      )
      ..loadHtmlString(widget.htmlContent);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        bottom: _isLoading
            ? PreferredSize(
                preferredSize: const Size.fromHeight(2),
                child: LinearProgressIndicator(
                  value: _progress,
                  backgroundColor: Colors.transparent,
                ),
              )
            : null,
      ),
      body: WebViewWidget(controller: _controller),
    );
  }
}

class _ImageBulletinCard extends StatelessWidget {
  const _ImageBulletinCard({
    required this.bulletin,
    required this.imageUrl,
    required this.onTap,
  });

  final Bulletin bulletin;
  final String imageUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.maxFinite,
      child: Card(
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Image(
                image: _bulletinBannerProvider(context, imageUrl),
                fit: BoxFit.fitWidth,
                width: double.maxFinite,
                filterQuality: FilterQuality.low,
                frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
                    frame == null ? const _BannerLoading() : child,
                errorBuilder: (_, __, ___) => const _BannerUnavailable(),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        bulletin.title,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Icon(
                      Icons.open_in_new_rounded,
                      size: 14,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.5),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Los banners vienen del CDN de Yostar, que publica PNG patológicos (uno de
/// 26 MB para 1650×900, casi todo un chunk XMP `iTXt`).
/// `SanitizedNetworkImage` los descarga y sanea en un isolate aparte.
///
/// `ResizeImage` acota la decodificación al ancho físico de pantalla, lo que
/// protege de PNG enormes que pesan poco pero explotan en GPU. En web se usa
/// `NetworkImage`: el `<img>` del navegador ya sanea y no necesita CORS.
ImageProvider _bulletinBannerProvider(BuildContext context, String url) {
  final int cacheWidth = (MediaQuery.sizeOf(context).width *
          MediaQuery.devicePixelRatioOf(context))
      .round();
  return ResizeImage(
    kIsWeb ? NetworkImage(url) : SanitizedNetworkImage(url),
    width: cacheWidth,
  );
}

class _BannerLoading extends StatelessWidget {
  const _BannerLoading();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 160,
      color: Theme.of(context)
          .colorScheme
          .surfaceContainerHighest
          .withValues(alpha: 0.5),
    );
  }
}

class _BannerUnavailable extends StatelessWidget {
  const _BannerUnavailable();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 160,
      color: Theme.of(context)
          .colorScheme
          .surfaceContainerHighest
          .withValues(alpha: 0.5),
      child: Center(
        child: Icon(
          Icons.image_not_supported_outlined,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.4),
        ),
      ),
    );
  }
}

class _ContentBulletinCard extends StatelessWidget {
  const _ContentBulletinCard({
    required this.bulletin,
    required this.onTap,
  });

  final Bulletin bulletin;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.maxFinite,
      child: Card(
        clipBehavior: Clip.antiAlias,
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              children: [
                Container(
                  width: 4,
                  height: 48,
                  decoration: BoxDecoration(
                    color: bulletin.groupColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        bulletin.title,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        bulletin.groupLabel,
                        style: TextStyle(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.5),
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                if (bulletin.jumpLink.isNotEmpty || bulletin.content.isNotEmpty)
                  Icon(
                    Icons.arrow_forward_ios_rounded,
                    size: 14,
                    color: Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.4),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AnnouncementsLoading extends StatelessWidget {
  const _AnnouncementsLoading();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const HomeTitle(label: 'News'),
        const SizedBox(height: 8.0),
        ...List.generate(
          2,
          (_) => Padding(
            padding: const EdgeInsets.only(bottom: 8.0),
            child: Container(
              width: double.maxFinite,
              height: 160,
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest
                    .withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
