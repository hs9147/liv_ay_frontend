import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import '../core/app_colors.dart';
import '../l10n/app_localizations.dart';

/// 약관 조회 — 이용약관 및 개인정보 처리방침 표시.
class TermsScreen extends StatefulWidget {
  final String type; // 'terms' | 'privacy'

  const TermsScreen({super.key, required this.type});

  @override
  State<TermsScreen> createState() => _TermsScreenState();
}

class _TermsScreenState extends State<TermsScreen> {
  String? _htmlContent;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _fetchHtml();
  }

  Future<void> _fetchHtml() async {
    try {
      final locale = Localizations.localeOf(context).languageCode;
      
      String subPath = '';
      if (locale == 'en') {
        subPath = 'en/';
      } else if (locale == 'ja') {
        subPath = 'ja/';
      } else if (locale == 'zh') {
        subPath = 'zh/';
      }
      
      final url = 'https://cho-fam.web.app/$subPath${widget.type}.html';
      final res = await http.get(Uri.parse(url));
      if (res.statusCode == 200) {
        if (mounted) {
          setState(() {
            _htmlContent = res.body;
            _loading = false;
          });
        }
        return;
      }
    } catch (e) {
      debugPrint('Failed to fetch terms html: $e');
    }
    if (mounted) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final title = widget.type == 'privacy' ? '개인정보처리방침' : l10n.termsTitle;

    return Scaffold(
      backgroundColor: context.colors.scaffoldBg,
      appBar: AppBar(title: Text(title)),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: _loading
                ? const SizedBox.shrink()
                : _htmlContent != null
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: _parseHtmlToWidgets(_htmlContent!, context),
                      )
                    : Text(
                        widget.type == 'privacy'
                            ? 'CHO-FAM 서비스는 이용자의 개인정보를 소중하게 관리합니다. 자세한 방침은 공식 웹사이트(https://cho-fam.web.app/privacy.html)에서 확인하실 수 있습니다.'
                            : l10n.authTermsText,
                        style: TextStyle(
                          color: context.colors.textSecondary,
                          fontSize: 14,
                          height: 1.6,
                        ),
                      ),
          ),
          if (_loading)
            Positioned(
              top: 0, left: 0, right: 0,
              child: LinearProgressIndicator(
                color: context.colors.accent,
                backgroundColor: Colors.transparent,
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _parseHtmlToWidgets(String html, BuildContext context) {
    String bodyContent = html;
    final bodyReg = RegExp(r'<body[^>]*>([\s\S]*?)</body>');
    final match = bodyReg.firstMatch(html);
    if (match != null) {
      bodyContent = match.group(1) ?? html;
    }
    
    bodyContent = bodyContent.replaceAll(RegExp(r'<nav[^>]*>[\s\S]*?</nav>'), '');
    bodyContent = bodyContent.replaceAll(RegExp(r'<footer[^>]*>[\s\S]*?</footer>'), '');

    final List<Widget> widgets = [];
    final regExp = RegExp(r'''<img[^>]+src=["']([^"']+)["'][^>]*>''');

    int lastIndex = 0;
    for (final match in regExp.allMatches(bodyContent)) {
      final beforeText = bodyContent.substring(lastIndex, match.start);
      if (beforeText.trim().isNotEmpty) {
        _addTextWidgets(beforeText, widgets, context);
      }

      final imgUrl = match.group(1);
      if (imgUrl != null) {
        widgets.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.network(
              imgUrl,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        ));
      }
      lastIndex = match.end;
    }

    if (lastIndex < bodyContent.length) {
      final remainingText = bodyContent.substring(lastIndex);
      _addTextWidgets(remainingText, widgets, context);
    }

    return widgets;
  }

  void _addTextWidgets(String html, List<Widget> widgets, BuildContext context) {
    final lines = html.split(RegExp(r'</?(p|h[1-6]|li|div)[^>]*>'));
    for (var line in lines) {
      final cleaned = _cleanHtmlTags(line);
      if (cleaned.isEmpty) continue;
      
      bool isHeader = line.contains(RegExp(r'<(h[1-6]|strong)')) || line.startsWith(RegExp(r'제[0-9]+조'));
      
      widgets.add(Padding(
        padding: EdgeInsets.only(bottom: isHeader ? 8.0 : 6.0, top: isHeader ? 12.0 : 0.0),
        child: Text(
          cleaned,
          style: TextStyle(
            fontSize: isHeader ? 16 : 14,
            fontWeight: isHeader ? FontWeight.bold : FontWeight.normal,
            color: isHeader ? context.colors.textPrimary : context.colors.textSecondary,
            height: 1.6,
          ),
        ),
      ));
    }
  }

  String _cleanHtmlTags(String html) {
    String text = html
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&amp;', '&');
    
    text = text.replaceAll(RegExp(r'<[^>]*>'), '');
    return text.trim();
  }
}
