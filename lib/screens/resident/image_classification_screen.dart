import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

// ─── THEME COLORS ───────────────────────────────────────────────────────────
const _bg = Color(0xFF0D1117);
const _surface = Color(0xFF161B22);
const _card = Color(0xFF21262D);
const _accent = Color(0xFF39D353);
const _accentDim = Color(0xFF238636);
const _accentGlow = Color(0x3339D353);
const _textPrimary = Color(0xFFE6EDF3);
const _textSecondary = Color(0xFF8B949E);
const _border = Color(0xFF30363D);
const _hazardous = Color(0xFFFF6B6B);
const _nonRecyclable = Color(0xFFFFB347);
const _organic = Color(0xFF6BCB77);
const _recyclable = Color(0xFF4D96FF);

class ImageClassificationScreen extends StatefulWidget {
  const ImageClassificationScreen({super.key});

  @override
  State<ImageClassificationScreen> createState() =>
      _ImageClassificationScreenState();
}

class _ImageClassificationScreenState extends State<ImageClassificationScreen>
    with TickerProviderStateMixin {
  File? selectedImage;
  Uint8List? webImage;
  String result = "";
  String errorMessage = "";
  bool isLoading = false;
  bool hasResult = false;

  final picker = ImagePicker();

  late AnimationController _pulseController;
  late AnimationController _resultController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _resultFadeAnimation;
  late Animation<Offset> _resultSlideAnimation;

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _resultController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _resultFadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _resultController, curve: Curves.easeOut),
    );

    _resultSlideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.3), end: Offset.zero).animate(
          CurvedAnimation(
            parent: _resultController,
            curve: Curves.easeOutCubic,
          ),
        );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _resultController.dispose();
    super.dispose();
  }

  Future<void> pickImage() async {
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      if (kIsWeb) {
        webImage = await picked.readAsBytes();
      } else {
        selectedImage = File(picked.path);
      }
      if (!mounted) return; // ← guard
      setState(() {
        result = "";
        errorMessage = "";
        hasResult = false;
      });
    }
  }

  bool get hasImage =>
      (kIsWeb && webImage != null) || (!kIsWeb && selectedImage != null);

  Future<void> classifyImage() async {
    if (!hasImage) return;

    if (!mounted) return; // ← guard
    setState(() {
      isLoading = true;
      errorMessage = "";
      result = "";
      hasResult = false;
    });

    try {
      Uint8List imageBytes;
      if (kIsWeb) {
        imageBytes = webImage!;
      } else {
        imageBytes = await selectedImage!.readAsBytes();
      }

      // ── FIX 1: Correct HuggingFace Spaces URL ──────────────────────────────
      // HuggingFace Spaces URL format: https://<user>-<space-name>.hf.space
      // For FastAPI route mounted under Gradio, use /predict_api directly.
      // If the space is sleeping, the first request wakes it up (can take ~30s).
      const apiUrl =
          "https://jayasri0509-waste-classifier-model.hf.space/predict";

      var request = http.MultipartRequest('POST', Uri.parse(apiUrl));

      // ── FIX 2: Add proper headers to avoid CORS preflight rejection ─────────
      request.headers.addAll({'Accept': 'application/json'});

      request.files.add(
        http.MultipartFile.fromBytes('file', imageBytes, filename: "image.jpg"),
      );

      // ── FIX 3: Add timeout so it doesn't hang forever ───────────────────────
      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 60), // HF spaces need time to wake up
        onTimeout: () {
          throw Exception(
            "Request timed out. The server may be waking up — please try again.",
          );
        },
      );

      final responseBody = await streamedResponse.stream.bytesToString();

      // ── FIX 4: Check HTTP status code before parsing ────────────────────────
      if (streamedResponse.statusCode != 200) {
        throw Exception(
          "Server returned ${streamedResponse.statusCode}: $responseBody",
        );
      }

      final jsonResponse = jsonDecode(responseBody);

      if (jsonResponse["prediction"] == null) {
        throw Exception("Unexpected response format: $responseBody");
      }

      if (!mounted) return; // ← guard: user may have navigated away
      setState(() {
        result = jsonResponse["prediction"];
        hasResult = true;
        isLoading = false;
      });

      _resultController.forward(from: 0);
    } catch (e) {
      if (!mounted) return; // ← guard: same for error path
      setState(() {
        errorMessage = e.toString().replaceFirst("Exception: ", "");
        isLoading = false;
      });
    }
  }

  Color _categoryColor(String label) {
    switch (label.toLowerCase()) {
      case "hazardous":
        return _hazardous;
      case "non-recyclable":
        return _nonRecyclable;
      case "organic":
        return _organic;
      case "recyclable":
        return _recyclable;
      default:
        return _accent;
    }
  }

  IconData _categoryIcon(String label) {
    switch (label.toLowerCase()) {
      case "hazardous":
        return Icons.warning_amber_rounded;
      case "non-recyclable":
        return Icons.delete_outline_rounded;
      case "organic":
        return Icons.eco_rounded;
      case "recyclable":
        return Icons.recycling_rounded;
      default:
        return Icons.help_outline_rounded;
    }
  }

  String _categoryDescription(String label) {
    switch (label.toLowerCase()) {
      case "hazardous":
        return "Requires special disposal. Do not mix with regular waste.";
      case "non-recyclable":
        return "Goes into general waste. Cannot be recycled.";
      case "organic":
        return "Compostable material. Great for composting bins.";
      case "recyclable":
        return "Can be recycled. Place in the recycling bin.";
      default:
        return "";
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
          child: Column(
            children: [
              _buildHeader(),
              const SizedBox(height: 36),
              _buildMainCard(),
              const SizedBox(height: 20),
              if (hasResult) _buildResultCard(),
              if (errorMessage.isNotEmpty) _buildErrorCard(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        // Logo icon
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: _accentGlow,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _accentDim, width: 1.5),
            boxShadow: [
              BoxShadow(color: _accentGlow, blurRadius: 20, spreadRadius: 2),
            ],
          ),
          child: const Icon(Icons.recycling_rounded, color: _accent, size: 32),
        ),
        const SizedBox(height: 16),
        const Text(
          "EcoScan",
          style: TextStyle(
            fontFamily: 'Georgia',
            fontSize: 36,
            fontWeight: FontWeight.w700,
            color: _textPrimary,
            letterSpacing: -1,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          "AI-powered waste classification",
          style: TextStyle(
            fontSize: 14,
            color: _textSecondary,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 16),
        // Category pills
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _pill("Hazardous", _hazardous),
            const SizedBox(width: 8),
            _pill("Non-Recyclable", _nonRecyclable),
            const SizedBox(width: 8),
            _pill("Organic", _organic),
            const SizedBox(width: 8),
            _pill("Recyclable", _recyclable),
          ],
        ),
      ],
    );
  }

  Widget _pill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.35), width: 1),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          color: color,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _buildMainCard() {
    return Container(
      width: 520,
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _border, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.4),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: [
          // Image area
          _buildImageArea(),
          // Divider
          Container(height: 1, color: _border),
          // Controls
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(child: _buildUploadButton()),
                    const SizedBox(width: 12),
                    Expanded(child: _buildClassifyButton()),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImageArea() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      height: 260,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        color: _card,
      ),
      clipBehavior: Clip.antiAlias,
      child: hasImage
          ? Stack(
              fit: StackFit.expand,
              children: [
                kIsWeb
                    ? Image.memory(webImage!, fit: BoxFit.cover)
                    : Image.file(selectedImage!, fit: BoxFit.cover),
                // Overlay gradient
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    height: 60,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [_surface.withOpacity(0.8), Colors.transparent],
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _accentDim.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle, color: _accent, size: 13),
                        SizedBox(width: 5),
                        Text(
                          "Image ready",
                          style: TextStyle(
                            color: _accent,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            )
          : InkWell(
              onTap: pickImage,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  AnimatedBuilder(
                    animation: _pulseAnimation,
                    builder: (_, child) => Transform.scale(
                      scale: _pulseAnimation.value,
                      child: child,
                    ),
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: _accentGlow,
                        shape: BoxShape.circle,
                        border: Border.all(color: _accentDim, width: 1.5),
                      ),
                      child: const Icon(
                        Icons.add_photo_alternate_outlined,
                        color: _accent,
                        size: 32,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    "Drop your image here",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: _textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    "or click to browse files",
                    style: TextStyle(fontSize: 13, color: _textSecondary),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: _card,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: _border),
                    ),
                    child: const Text(
                      "JPG · PNG · WEBP",
                      style: TextStyle(
                        fontSize: 11,
                        color: _textSecondary,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildUploadButton() {
    return OutlinedButton.icon(
      onPressed: pickImage,
      icon: const Icon(Icons.upload_rounded, size: 17),
      label: const Text("Upload"),
      style: OutlinedButton.styleFrom(
        foregroundColor: _textPrimary,
        side: const BorderSide(color: _border),
        backgroundColor: _card,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
      ),
    );
  }

  Widget _buildClassifyButton() {
    return ElevatedButton.icon(
      onPressed: hasImage && !isLoading ? classifyImage : null,
      icon: isLoading
          ? SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: _bg),
            )
          : const Icon(Icons.auto_awesome_rounded, size: 17),
      label: Text(isLoading ? "Analyzing..." : "Classify"),
      style: ElevatedButton.styleFrom(
        backgroundColor: _accent,
        foregroundColor: _bg,
        disabledBackgroundColor: _accentDim.withOpacity(0.4),
        disabledForegroundColor: _textSecondary,
        padding: const EdgeInsets.symmetric(vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        elevation: 0,
      ),
    );
  }

  Widget _buildResultCard() {
    final color = _categoryColor(result);
    final icon = _categoryIcon(result);
    final desc = _categoryDescription(result);

    return FadeTransition(
      opacity: _resultFadeAnimation,
      child: SlideTransition(
        position: _resultSlideAnimation,
        child: Container(
          width: 520,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withOpacity(0.4), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: color.withOpacity(0.1),
                blurRadius: 20,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: color.withOpacity(0.4)),
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Classification Result",
                      style: TextStyle(
                        fontSize: 11,
                        color: _textSecondary,
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      result,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                        color: color,
                        fontFamily: 'Georgia',
                      ),
                    ),
                    if (desc.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        desc,
                        style: const TextStyle(
                          fontSize: 13,
                          color: _textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildErrorCard() {
    return Container(
      width: 520,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _hazardous.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _hazardous.withOpacity(0.35), width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline_rounded, color: _hazardous, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Classification Failed",
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _hazardous,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  errorMessage,
                  style: const TextStyle(
                    fontSize: 12,
                    color: _textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  "💡 Tip: HuggingFace free spaces sleep after inactivity. Try again in ~30 seconds.",
                  style: TextStyle(
                    fontSize: 11,
                    color: _textSecondary,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
