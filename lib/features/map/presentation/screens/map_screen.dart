import 'package:flutter/material.dart';
import 'package:mappls_gl/mappls_gl.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  MapplsMapController? mapController;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MainStnd Map & Routing'),
      ),
      body: MapplsMap(
        initialCameraPosition: const CameraPosition(
          target: LatLng(12.9716, 77.5946), // Default starting coordinates
          zoom: 14.0,
        ),
        onMapCreated: (controller) {
          mapController = controller;
        },
        myLocationEnabled: true,
        myLocationTrackingMode: MyLocationTrackingMode.tracking,
      ),
    );
  }
}