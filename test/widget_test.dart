import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:task_manager_app/main.dart';

void main() {
  testWidgets('Task Manager basic UI test', (WidgetTester tester) async {
    // Build and render the app
    await tester.pumpWidget(TaskManagerApp());
    await tester.pumpAndSettle();

    // Check that the AppBar with the title exists
    expect(find.text('Task Manager'), findsOneWidget);

    // Find widgets
    final textField = find.byType(TextField);
    final addButton = find.widgetWithText(ElevatedButton, 'Add');

    // Enter a task into the text field
    await tester.enterText(textField, 'Buy milk');
    await tester.tap(addButton);
    await tester.pumpAndSettle();

    // Verify the new task appears in the list
    expect(find.text('Buy milk'), findsOneWidget);

    // Tap the checkbox to mark as complete
    final checkbox = find.byType(Checkbox).first;
    await tester.tap(checkbox);
    await tester.pumpAndSettle();

    // Tap the delete icon to remove the task
    final deleteIcon = find.byIcon(Icons.delete).first;
    await tester.tap(deleteIcon);
    await tester.pumpAndSettle();

    // Verify the task is deleted
    expect(find.text('Buy milk'), findsNothing);
  });
}
