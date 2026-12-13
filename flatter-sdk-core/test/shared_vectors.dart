import 'dart:io';

Iterable<List<String>> fixture(String name) => File('test/resources/$name.txt')
    .readAsLinesSync()
    .where((row) => row.isNotEmpty && !row.startsWith('#'))
    .map((row) => row.split('|'));
