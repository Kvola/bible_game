import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../providers/game_provider.dart';
import '../models/bible.dart';
import '../config/theme.dart';

/// Widget pour sélectionner un livre de la Bible
class BookSelector extends StatefulWidget {
  final int? selectedBookId;
  final Function(int) onBookSelected;
  final List<BibleBook>? books;

  const BookSelector({
    super.key,
    this.selectedBookId,
    required this.onBookSelected,
    this.books,
  });

  @override
  State<BookSelector> createState() => _BookSelectorState();
}

class _BookSelectorState extends State<BookSelector>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _searchController = TextEditingController();
  List<BibleBook> _filteredBooks = [];
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadBooks();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  List<BibleBook> get _allBooks {
    if (widget.books != null && widget.books!.isNotEmpty) {
      return widget.books!;
    }
    return context.read<GameProvider>().bibleBooks;
  }

  Future<void> _loadBooks() async {
    if (widget.books != null && widget.books!.isNotEmpty) {
      setState(() => _filteredBooks = widget.books!);
      return;
    }
    final provider = context.read<GameProvider>();
    await provider.loadBibleBooks();
    if (mounted) {
      setState(() {
        _filteredBooks = provider.bibleBooks;
      });
    }
  }

  void _filterBooks(String query) {
    final allBooks = _allBooks;
    if (query.isEmpty) {
      setState(() => _filteredBooks = allBooks);
    } else {
      setState(() {
        _filteredBooks = allBooks
            .where((book) =>
                book.name.toLowerCase().contains(query.toLowerCase()) ||
                book.abbreviation.toLowerCase().contains(query.toLowerCase()))
            .toList();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final allBooks = _allBooks;
    final selectedBook = widget.selectedBookId != null
        ? allBooks.firstWhere(
            (b) => b.id == widget.selectedBookId,
            orElse: () => BibleBook(
              id: 0,
              name: 'Inconnu',
              testament: 'old',
              testamentLabel: 'Ancien Testament',
              sequence: 0,
              chapterCount: 0,
              verseCount: 0,
            ),
          )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Livre sélectionné ou bouton de sélection
        InkWell(
          onTap: () => setState(() => _isExpanded = !_isExpanded),
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border.all(
                color: widget.selectedBookId != null
                    ? AppTheme.successColor
                    : AppTheme.borderColor(context),
              ),
              borderRadius: BorderRadius.circular(12),
              color: widget.selectedBookId != null
                  ? AppTheme.successColor.withOpacity(0.05)
                  : null,
            ),
            child: Row(
              children: [
                Icon(
                  Icons.book,
                  color: widget.selectedBookId != null
                      ? AppTheme.successColor
                      : AppTheme.subtitleColor(context),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: selectedBook != null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              selectedBook.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              '${selectedBook.testament == 'old' ? 'Ancien' : 'Nouveau'} Testament • ${selectedBook.chaptersCount} chapitres',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.subtitleColor(context),
                              ),
                            ),
                          ],
                        )
                      : const Text(
                          'Appuyez pour sélectionner un livre',
                          style: TextStyle(color: Colors.grey),
                        ),
                ),
                Icon(
                  _isExpanded
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                ),
              ],
            ),
          ),
        ),

        // Liste des livres (expandable)
        AnimatedSize(
          duration: const Duration(milliseconds: 300),
          child: _isExpanded
              ? Container(
                  margin: const EdgeInsets.only(top: 8),
                  decoration: BoxDecoration(
                    border: Border.all(color: AppTheme.borderColor(context)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      // Barre de recherche
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: TextField(
                          controller: _searchController,
                          decoration: InputDecoration(
                            hintText: 'Rechercher un livre...',
                            prefixIcon: const Icon(Icons.search),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            isDense: true,
                          ),
                          onChanged: _filterBooks,
                        ),
                      ),

                      // Onglets AT/NT
                      TabBar(
                        controller: _tabController,
                        tabs: const [
                          Tab(text: 'Ancien Testament'),
                          Tab(text: 'Nouveau Testament'),
                        ],
                        labelColor: AppTheme.primaryColor,
                        indicatorColor: AppTheme.primaryColor,
                      ),

                      // Liste des livres
                      SizedBox(
                        height: 300,
                        child: TabBarView(
                          controller: _tabController,
                          children: [
                            _buildBookList('old'),
                            _buildBookList('new'),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildBookList(String testament) {
    final books = _filteredBooks
        .where((b) => b.testament == testament)
        .toList()
      ..sort((a, b) => a.order.compareTo(b.order));

    if (books.isEmpty) {
      return Center(
        child: Text(
          'Aucun livre trouvé',
          style: TextStyle(color: AppTheme.subtitleColor(context)),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      itemCount: books.length,
      itemBuilder: (context, index) {
        final book = books[index];
        final isSelected = book.id == widget.selectedBookId;

        return ListTile(
          dense: true,
          selected: isSelected,
          selectedTileColor: AppTheme.primaryColor.withOpacity(0.1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          leading: CircleAvatar(
            radius: 16,
            backgroundColor: isSelected
                ? AppTheme.primaryColor
                : AppTheme.unselectedBg(context),
            child: Text(
              book.abbreviation.substring(0, 2),
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: isSelected ? Colors.white : AppTheme.unselectedText(context),
              ),
            ),
          ),
          title: Text(
            book.name,
            style: TextStyle(
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          subtitle: Text(
            '${book.chaptersCount} chapitres',
            style: const TextStyle(fontSize: 11),
          ),
          trailing: isSelected
              ? const Icon(Icons.check_circle, color: AppTheme.successColor)
              : null,
          onTap: () {
            widget.onBookSelected(book.id);
            setState(() => _isExpanded = false);
          },
        ).animate().fadeIn(delay: (30 * index).ms);
      },
    );
  }
}

/// Widget affichant un timer circulaire
class CircularTimer extends StatelessWidget {
  final int seconds;
  final int totalSeconds;
  final double size;

  const CircularTimer({
    super.key,
    required this.seconds,
    required this.totalSeconds,
    this.size = 60,
  });

  @override
  Widget build(BuildContext context) {
    final progress = seconds / totalSeconds;
    final isLow = seconds <= 10;

    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          // Background circle
          CircularProgressIndicator(
            value: 1,
            strokeWidth: 4,
            valueColor: AlwaysStoppedAnimation(AppTheme.progressTrackColor(context)),
          ),
          // Progress circle
          CircularProgressIndicator(
            value: progress,
            strokeWidth: 4,
            valueColor: AlwaysStoppedAnimation(
              isLow ? AppTheme.errorColor : AppTheme.primaryColor,
            ),
          ),
          // Timer text
          Center(
            child: Text(
              '$seconds',
              style: TextStyle(
                fontSize: size * 0.35,
                fontWeight: FontWeight.bold,
                color: isLow ? AppTheme.errorColor : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Widget pour afficher une carte de réponse
class AnswerCard extends StatelessWidget {
  final String text;
  final bool isSelected;
  final bool? isCorrect;
  final VoidCallback? onTap;

  const AnswerCard({
    super.key,
    required this.text,
    this.isSelected = false,
    this.isCorrect,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Color? backgroundColor;
    Color? borderColor;

    if (isCorrect != null) {
      if (isCorrect!) {
        backgroundColor = AppTheme.successColor.withOpacity(0.1);
        borderColor = AppTheme.successColor;
      } else if (isSelected) {
        backgroundColor = AppTheme.errorColor.withOpacity(0.1);
        borderColor = AppTheme.errorColor;
      }
    } else if (isSelected) {
      backgroundColor = AppTheme.primaryColor.withOpacity(0.1);
      borderColor = AppTheme.primaryColor;
    }

    return Card(
      color: backgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: borderColor ?? Colors.transparent,
          width: 2,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: isSelected ? FontWeight.bold : null,
                  ),
                ),
              ),
              if (isCorrect != null)
                Icon(
                  isCorrect! ? Icons.check_circle : Icons.cancel,
                  color: isCorrect! ? AppTheme.successColor : AppTheme.errorColor,
                )
              else if (isSelected)
                const Icon(
                  Icons.radio_button_checked,
                  color: AppTheme.primaryColor,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Widget badge pour afficher le rang
class RankBadge extends StatelessWidget {
  final String rank;
  final double size;

  const RankBadge({
    super.key,
    required this.rank,
    this.size = 24,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: size * 0.5,
        vertical: size * 0.2,
      ),
      decoration: BoxDecoration(
        color: AppTheme.getRankColor(rank),
        borderRadius: BorderRadius.circular(size),
      ),
      child: Text(
        _getRankLabel(rank),
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  String _getRankLabel(String rank) {
    switch (rank) {
      case 'beginner':
        return 'Débutant';
      case 'intermediate':
        return 'Intermédiaire';
      case 'advanced':
        return 'Avancé';
      case 'expert':
        return 'Expert';
      case 'master':
        return 'Maître';
      default:
        return rank;
    }
  }
}

/// Widget shimmer pour le chargement
class ShimmerCard extends StatelessWidget {
  final double height;

  const ShimmerCard({super.key, this.height = 80});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.shimmerBaseColor(context),
        borderRadius: BorderRadius.circular(12),
      ),
    );
  }
}
