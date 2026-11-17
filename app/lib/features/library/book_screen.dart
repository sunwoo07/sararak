import 'package:flutter/material.dart';

class BookScreen extends StatelessWidget {
  const BookScreen({super.key, required this.isbn});

  final String isbn;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(),
    body: const Center(child: Text('책')),
  );
}
