import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_iconly/flutter_iconly.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:kartal/kartal.dart';

class SearchWidget extends StatelessWidget {
  const SearchWidget({super.key, this.onChanged, this.onClear, required this.controller});
  final TextEditingController controller;
  final void Function(String)? onChanged;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(10.0),
      child: ListTile(
        tileColor: Colors.grey.shade200,
        minVerticalPadding: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r), side: BorderSide(color: Colors.grey.shade200)),
        leading: const Icon(
          IconlyLight.search,
          color: Colors.black,
        ),
        title: TextField(
            controller: controller,
            style: TextStyle(color: Colors.black, fontSize: 16.sp, fontWeight: FontWeight.w600),
            decoration: InputDecoration(hintText: 'search_hint'.tr, hintStyle: TextStyle(color: Colors.grey, fontSize: 14.sp), border: InputBorder.none),
            onChanged: onChanged),
        contentPadding: EdgeInsets.only(left: 15.w, bottom: 0, top: 0),
        trailing: Padding(
          padding: const EdgeInsets.only(right: 10),
          child: IconButton(
              icon: Icon(
                CupertinoIcons.xmark_circle,
                color: Colors.black,
              ),
              onPressed: onClear),
        ),
      ),
    );
  }
}
