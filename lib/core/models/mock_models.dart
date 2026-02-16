// Assumptions:
// - Mock project data structure with id, name, thumbnail path, and date
// - Recent projects are stored as a simple list
// - No real data persistence needed

class MockProject {
  final String id;
  final String name;
  final String thumbnailPath;
  final DateTime lastModified;

  MockProject({
    required this.id,
    required this.name,
    required this.thumbnailPath,
    required this.lastModified,
  });
}

class MockData {
  static List<MockProject> getRecentProjects() {
    return [
      MockProject(
        id: '1',
        name: 'Project 1',
        thumbnailPath: 'assets/thumb1.jpg',
        lastModified: DateTime.now().subtract(const Duration(days: 2)),
      ),
      MockProject(
        id: '2',
        name: 'Project 2',
        thumbnailPath: 'assets/thumb2.jpg',
        lastModified: DateTime.now().subtract(const Duration(days: 5)),
      ),
      MockProject(
        id: '3',
        name: 'Project 3',
        thumbnailPath: 'assets/thumb3.jpg',
        lastModified: DateTime.now().subtract(const Duration(days: 7)),
      ),
    ];
  }
}

