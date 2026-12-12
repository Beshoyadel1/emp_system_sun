// SAN – Petrol module: colours and small widgets matching the SUN Figma system
// (Readex Pro, Primary #FF671D, Box-table rows, pill buttons, Form fields 40h radius 20).
// If the app already exposes these tokens/components, replace the references here with the app's own.
import 'package:flutter/material.dart';

class SanColors {
  static const primary = Color(0xFFFF671D);
  static const primary600 = Color(0xFFD65718);
  static const primary700 = Color(0xFFAD4614);
  static const primary100 = Color(0xFFFFC8AE);
  static const primary50 = Color(0xFFFFD4C0);
  static const blue900 = Color(0xFF3F5152); // company sidebar / dark cards
  static const blue100 = Color(0xFFE2F5F5);
  static const blue50 = Color(0xFFE9F7F7);
  static const black500 = Color(0xFF101820);
  static const black400 = Color(0xFF363D44);
  static const black300 = Color(0xFF5C6267);
  static const black200 = Color(0xFF83878B);
  static const black25 = Color(0xFFE4E5E6);
  static const secondary =
      Color(0xFF003B4A); // employees sidebar / attendant buttons
  static const sea = Color(0xFF007A8A);
  static const sea600 = Color(0xFF006674);
  static const bg = Color(0xFFF9FAFF);
  static const danger = Color(0xFFB42318);
  static const dangerBg = Color(0xFFFDE2E1);
}

/// Amount displayed with the employee portal currency icon.
class RiyalAmount extends StatelessWidget {
  const RiyalAmount(this.value,
      {super.key,
      this.size = 14,
      this.color = SanColors.black500,
      this.symbolColor = SanColors.primary,
      this.weight = FontWeight.w400});
  final String value;
  final double size;
  final Color color;
  final Color symbolColor;
  final FontWeight weight;
  @override
  Widget build(BuildContext context) => Wrap(
          spacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(value,
                style: TextStyle(
                    fontSize: size, color: color, fontWeight: weight)),
            Image.asset('assets/images/sar_logo_emp.png',
                width: size, height: size, color: symbolColor),
          ]);
}

/// Status chip (ok / wait / bad / grey).
class SanChip extends StatelessWidget {
  const SanChip(this.text, {super.key, this.kind = 'grey'});
  final String text;
  final String kind;
  @override
  Widget build(BuildContext context) {
    final c = switch (kind) {
      'ok' => (SanColors.blue50, SanColors.sea600),
      'wait' => (SanColors.primary50, SanColors.primary700),
      'bad' => (SanColors.dangerBg, SanColors.danger),
      _ => (SanColors.black25, SanColors.black400),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration:
          BoxDecoration(color: c.$1, borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(fontSize: 12, color: c.$2)),
    );
  }
}

/// "Box-table" cell: small grey label + value.
class BoxCell extends StatelessWidget {
  const BoxCell(
      {super.key,
      required this.label,
      required this.value,
      this.width = 162,
      this.avatar});
  final String label;
  final Widget value;
  final double width;
  final String? avatar;
  @override
  Widget build(BuildContext context) {
    final col = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: const TextStyle(fontSize: 12, color: SanColors.black200)),
          const SizedBox(height: 4),
          DefaultTextStyle.merge(
              style: const TextStyle(fontSize: 14, color: SanColors.black500),
              child: value),
        ]);
    return SizedBox(
      width: width,
      child: avatar == null
          ? col
          : Row(children: [
              CircleAvatar(
                  radius: 16,
                  backgroundColor: SanColors.blue100,
                  child: Text(avatar!,
                      style: const TextStyle(
                          fontSize: 12, color: SanColors.blue900))),
              const SizedBox(width: 8),
              Flexible(child: col),
            ]),
    );
  }
}

/// White row with border (Box-table row: min height 81, padding 16/24, radius 10).
class BoxRow extends StatelessWidget {
  const BoxRow({super.key, required this.cells, this.actions = const []});
  final List<Widget> cells;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 81),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: SanColors.black25)),
        child: Row(children: [
          Expanded(
              child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: cells))),
          ...actions.expand((a) => [const SizedBox(width: 8), a]),
        ]),
      );
}

class PillButton extends StatelessWidget {
  const PillButton(this.text,
      {super.key,
      this.onPressed,
      this.outline = false,
      this.color = SanColors.primary,
      this.icon,
      this.height = 36,
      this.loading = false});
  final String text;
  final VoidCallback? onPressed;
  final bool outline;
  final Color color;
  final IconData? icon;
  final double height;
  final bool loading;
  @override
  Widget build(BuildContext context) {
    final child = loading
        ? SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
                strokeWidth: 2, color: outline ? color : Colors.white))
        : Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              Icon(icon, size: 18),
              const SizedBox(width: 6)
            ],
            Flexible(
              child: Text(text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14)),
            ),
          ]);
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(20));
    const pad = EdgeInsets.symmetric(horizontal: 16, vertical: 6);
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: outline
          ? OutlinedButton(
              onPressed: loading ? null : onPressed,
              style: OutlinedButton.styleFrom(
                  foregroundColor: color,
                  side: BorderSide(color: color),
                  shape: shape,
                  padding: pad),
              child: child)
          : ElevatedButton(
              onPressed: loading ? null : onPressed,
              style: ElevatedButton.styleFrom(
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: shape,
                  padding: pad),
              child: child),
    );
  }
}

/// Form field (40h, radius 20, border #E4E5E6) with label above.
class SanField extends StatelessWidget {
  const SanField(
      {super.key,
      required this.label,
      this.controller,
      this.hint,
      this.suffix,
      this.keyboardType,
      this.width = 471,
      this.enabled = true,
      this.onChanged,
      this.onSubmitted});
  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? suffix;
  final TextInputType? keyboardType;
  final double width;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label,
              style: const TextStyle(fontSize: 14, color: SanColors.black500)),
          const SizedBox(height: 8),
          SizedBox(
            height: 40,
            child: TextField(
              controller: controller,
              enabled: enabled,
              keyboardType: keyboardType,
              onChanged: onChanged,
              onSubmitted: onSubmitted,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: hint,
                suffixText: suffix,
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: const BorderSide(color: SanColors.black25)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: const BorderSide(color: SanColors.black25)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: const BorderSide(color: SanColors.primary)),
              ),
            ),
          ),
        ]),
      );
}

/// Section card (white, radius 10, padding 32) used by the web portals.
class SanCard extends StatelessWidget {
  const SanCard({super.key, required this.child, this.padding = 32});
  final Widget child;
  final double padding;
  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.all(padding),
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(10)),
        child: child,
      );
}

class SanSectionHeader extends StatelessWidget {
  const SanSectionHeader(
      {super.key, required this.title, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  @override
  Widget build(BuildContext context) =>
      Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFF111111))),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(subtitle!,
                  style:
                      const TextStyle(fontSize: 14, color: SanColors.black200))
            ],
          ]),
        ),
        if (trailing != null) trailing!,
      ]);
}

/// Pill tabs (37h, active orange).
class SanTabs extends StatelessWidget {
  const SanTabs(
      {super.key,
      required this.items,
      required this.index,
      required this.onChanged});
  final List<String> items;
  final int index;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (var i = 0; i < items.length; i++)
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => onChanged(i),
            child: Container(
              height: 37,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: i == index ? SanColors.primary : SanColors.black25,
                  borderRadius: BorderRadius.circular(20)),
              child: Text(items[i],
                  style: TextStyle(
                      fontSize: 14,
                      color: i == index ? Colors.white : SanColors.black300)),
            ),
          ),
      ]);
}

void showSanSnack(BuildContext context, String msg, {bool error = false}) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: error ? SanColors.danger : SanColors.sea600));
