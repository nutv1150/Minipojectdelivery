import 'dart:async';
import 'dart:developer';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:get/route_manager.dart';

class FirebasePage extends StatefulWidget {
  const FirebasePage({super.key});

  @override
  State<FirebasePage> createState() => _FirebasePageState();
}

class _FirebasePageState extends State<FirebasePage> {
  var docCtl = TextEditingController();
  var nameCtl = TextEditingController();
  var messageCtl = TextEditingController();
  var db = FirebaseFirestore.instance;
  StreamSubscription? listener;
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(
          controller: docCtl,
          decoration: InputDecoration(labelText: 'Document'),
        ),
        TextField(
          controller: nameCtl,
          decoration: InputDecoration(labelText: 'name'),
        ),
        TextField(
          controller: messageCtl,
          decoration: InputDecoration(labelText: 'Message'),
        ),
        Column(
          children: [
            FilledButton(onPressed: addData, child: Text('Add Data')),
            FilledButton(onPressed: queryData, child: Text('Query Data')),
            FilledButton(onPressed: readData, child: Text('Read Data')),
            FilledButton(
              onPressed: startRealTimeGet,
              child: Text('Start Real-Time '),
            ),
            FilledButton(
              onPressed: stopRealTimeGet,
              child: Text('Stop Real-Time '),
            ),
          ],
        ),
      ],
    );
  }

  void addData() {
    var data = {
      'name': nameCtl.text,
      'message': messageCtl.text,
      'createAt': DateTime.timestamp(),
    };
    db.collection('inbox').doc(docCtl.text).set(data);
  }

  void readData() async {
    DocumentSnapshot result = await db
        .collection('inbox')
        .doc(docCtl.text)
        .get();

    var data = result.data();
    log(data.toString());
  }

  void queryData() async {
    var inboxRef = db.collection('inbox');
    var query = inboxRef.where("name", isEqualTo: nameCtl.text);
    var result = await query.get();
    if (result.docs.isNotEmpty) {
      log(result.docs.first.data()['message']);
    }
  }

  void startRealTimeGet() async {
    final docRef = db.collection("inbox").doc(docCtl.text);
    if (listener != null) {
      await listener!.cancel();
      listener = null;
    }
    listener = docRef.snapshots().listen((event) {
      var data = event.data();
      Get.snackbar(data!.toString(), data.toString());
      log("current data: ${event.data()}");
    }, onError: (error) => log("Listen failed: $error"));
  }

  void stopRealTimeGet() async {
    try {
      if (listener != null) {
        await listener!.cancel();
        listener = null;
      }
    } catch (e) {
      log('Listener is not running...');
    }
  }
}
