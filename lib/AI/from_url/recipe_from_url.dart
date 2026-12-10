import 'package:aikitchen/models/prompt.dart';
import 'package:aikitchen/models/recipe.dart';
import 'package:aikitchen/models/recipe_screen_arguments.dart';
import 'package:aikitchen/navigation/app_routes.dart';
import 'package:aikitchen/services/html_text_extractor.dart';
import 'package:aikitchen/services/json_documents.dart';
import 'package:aikitchen/services/share_recipe_service.dart';
import 'package:aikitchen/services/web_page_fetcher.dart';
import 'package:aikitchen/singleton/app_singleton.dart';
import 'package:aikitchen/theme/cooking_theme.dart';
import 'package:aikitchen/widgets/toaster.dart';
import 'package:aikitchen/widgets/ui/ui.dart';
import 'package:flutter/material.dart';

/// Modo "desde una URL" del centro de búsqueda. Sin `Scaffold` propio.
///
/// Descarga la página (en navegador, a través de un proxy: ver
/// [WebPageFetcher]), se queda con su texto (ver [HtmlTextExtractor]) y le
/// pide a la IA que saque de él la receta.
class RecipeFromUrl extends StatefulWidget {
  const RecipeFromUrl({super.key});

  @override
  State<RecipeFromUrl> createState() => _RecipeFromUrlState();
}

class _RecipeFromUrlState extends State<RecipeFromUrl> {
  final _urlController = TextEditingController();
  Recipe? _recipe;
  bool _loading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _extractFromUrl() async {
    final url = _urlController.text.trim();
    if (url.isEmpty) {
      Toaster.showWarning('Introduce una URL');
      return;
    }
    final uri = Uri.tryParse(url);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      Toaster.showWarning('La URL debe empezar por http:// o https://');
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _recipe = null;
      _errorMessage = null;
    });

    try {
      final html = await WebPageFetcher().fetch(uri);
      final pageText = HtmlTextExtractor.extract(html);
      if (pageText.trim().isEmpty) {
        _handleError('La página no tiene texto que se pueda leer.');
        return;
      }
      if (!mounted) return;

      final aiResponse = await AppSingleton().generateContent(
        Prompt.recipeFromWebTextPrompt(
          pageText,
          AppSingleton().personality,
          AppSingleton().idioma,
        ),
        context,
      );
      if (!mounted) return;

      final recipes = Recipe.fromJsonList(aiResponse);
      if (recipes.isEmpty) {
        _handleError('No se ha encontrado ninguna receta en esa página.');
        return;
      }

      setState(() {
        _recipe = recipes.first;
        _loading = false;
      });
      Toaster.showSuccess('¡Receta extraída con éxito!');
    } on NoApiKeyException {
      if (mounted) setState(() => _loading = false);
    } on WebPageFetchException catch (e) {
      _handleError(e.message);
    } catch (e) {
      _handleError(e.toString());
    }
  }

  void _handleError(String error) {
    if (!mounted) return;
    final message = error.replaceFirst(RegExp(r'^\w*Exception:\s*'), '').trim();
    setState(() {
      _loading = false;
      _errorMessage = message;
    });
    Toaster.showError(message);
  }

  void _onFavRecipe(Recipe recipe) {
    final isFav = AppSingleton().recetasFavoritas.any((r) => r.nombre == recipe.nombre);
    if (isFav) {
      AppSingleton().recetasFavoritas.removeWhere((r) => r.nombre == recipe.nombre);
      Toaster.showWarning('Eliminado de favoritos');
      if (recipe.id != null) JsonDocumentsService().removeFavRecipe(recipe.id!);
    } else {
      AppSingleton().recetasFavoritas.add(recipe);
      Toaster.showSuccess('¡Guardado en favoritos!');
      JsonDocumentsService().addFavRecipe(recipe);
    }
    setState(() {});
  }

  void _openRecipe(Recipe recipe) {
    final inputUrl = _urlController.text.trim();
    Navigator.pushNamed(
      context,
      AppRoutes.recipe,
      arguments: RecipeScreenArguments(
        recipe: recipe,
        url: inputUrl.isNotEmpty ? inputUrl : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    final theme = Theme.of(context);

    return ListView(
      padding: const EdgeInsets.all(Spacing.lg),
      children: [
        TextField(
          controller: _urlController,
          keyboardType: TextInputType.url,
          autocorrect: false,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'https://...',
            prefixIcon: const Icon(Icons.link_rounded),
            suffixIcon: _urlController.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() => _urlController.clear()),
                  ),
          ),
          onSubmitted: (_) => _extractFromUrl(),
        ),
        const SizedBox(height: Spacing.lg),
        AiButton(
          label: 'Extraer receta',
          icon: Icons.download_rounded,
          onPressed: _extractFromUrl,
          expand: true,
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: Spacing.xl),
          AppCard(
            color: theme.colorScheme.errorContainer,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, color: theme.colorScheme.onErrorContainer),
                const SizedBox(width: Spacing.md),
                Expanded(
                  child: Text(
                    _errorMessage!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_recipe != null) ...[
          const SizedBox(height: Spacing.xl),
          RecipeCard(
            recipe: _recipe!,
            onTap: () => _openRecipe(_recipe!),
            isFavorite: AppSingleton().recetasFavoritas.any(
              (r) => r.nombre == _recipe!.nombre,
            ),
            onToggleFavorite: () => _onFavRecipe(_recipe!),
            trailing: IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: 'Compartir',
              onPressed: () => ShareRecipeService().shareRecipe([_recipe!]),
            ),
          ),
        ],
      ],
    );
  }
}
