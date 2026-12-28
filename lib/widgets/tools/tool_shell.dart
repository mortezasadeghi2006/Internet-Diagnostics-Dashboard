import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../constants.dart';
import '../neu_card.dart';
import '../section_header.dart';

/// قاب مشترک ابزارهای شبکه: کارت + تیتر + دکمه اجرا.
class ToolShell extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final Widget child;

  const ToolShell({
    super.key,
    required this.title,
    required this.icon,
    this.color = kCyan,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return NeuCard(
      borderRadius: 18,
      glowColor: color,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeader(title: title, icon: icon, color: color),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

/// ردیف ورودی متنی چپ‌به‌راست + دکمه اجرا.
class ToolInputRow extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final String buttonLabel;
  final bool busy;
  final VoidCallback onRun;
  final TextInputType keyboardType;

  const ToolInputRow({
    super.key,
    required this.controller,
    required this.hint,
    required this.buttonLabel,
    required this.busy,
    required this.onRun,
    this.keyboardType = TextInputType.url,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            textDirection: TextDirection.ltr,
            keyboardType: keyboardType,
            style: const TextStyle(color: Colors.white, fontSize: 13),
            onSubmitted: (_) => busy ? null : onRun(),
            decoration: InputDecoration(
              hintText: hint,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 11,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: busy ? null : onRun,
          style: FilledButton.styleFrom(
            backgroundColor: kCyan,
            foregroundColor: Colors.black87,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: busy
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.black87,
                  ),
                )
              : Text(
                  buttonLabel,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
        ),
      ],
    );
  }
}

/// ردیف نتیجه با دکمه کپی.
class CopyableRow extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const CopyableRow({
    super.key,
    required this.label,
    required this.value,
    this.color = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: const TextStyle(color: Colors.white54, fontSize: 12),
          ),
          Expanded(
            child: SelectableText(
              value,
              textDirection: TextDirection.ltr,
              style: TextStyle(
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            padding: EdgeInsets.zero,
            icon: const Icon(
              Icons.copy_rounded,
              color: Colors.white38,
              size: 16,
            ),
            tooltip: 'کپی',
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: value));
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('کپی شد')));
              }
            },
          ),
        ],
      ),
    );
  }
}

class ToolError extends StatelessWidget {
  final String message;
  const ToolError(this.message, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: kRed, size: 17),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: kRed, fontSize: 12, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }
}
