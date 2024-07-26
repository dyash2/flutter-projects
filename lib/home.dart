import 'dart:async';
import 'dart:typed_data';
import 'package:bluetooth_scanner/chat_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue/flutter_blue.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:image/image.dart' as Imag;

class BluetoothDevicesScreen extends StatefulWidget {
  const BluetoothDevicesScreen({super.key});

  @override
  _BluetoothDevicesScreenState createState() => _BluetoothDevicesScreenState();
}

class _BluetoothDevicesScreenState extends State<BluetoothDevicesScreen> {
  FlutterBlue flutterBlue = FlutterBlue.instance;
  final List<ScanResult> _scanResults = [];
  List<ScanResult> _filteredResults = [];
  StreamSubscription? _scanSubscription;
  final TextEditingController _searchController = TextEditingController();
  BluetoothDevice? _connectedDevice;

  @override
  void initState() {
    super.initState();
    _requestPermissions();
    _searchController.addListener(_filterResults);
  }

  Future<void> _requestPermissions() async {
    Map<Permission, PermissionStatus> statuses = await [
      Permission.bluetooth,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.bluetoothAdvertise,
      Permission.location,
    ].request();

    final allPermissionsGranted =
        statuses.values.every((status) => status.isGranted);

    if (allPermissionsGranted) {
      _startScan();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text('Permissions not granted. Cannot scan for devices.')),
      );
    }
  }

  void _startScan() {
    setState(() {
      _scanResults.clear();
    });
    flutterBlue.startScan(timeout: const Duration(seconds: 4));
    _scanSubscription = flutterBlue.scanResults.listen((results) {
      setState(() {
        _scanResults.clear();
        _scanResults.addAll(results);
        _filterResults();
      });
    });
  }

  void _stopScan() {
    flutterBlue.stopScan();
    _scanSubscription?.cancel();
    _scanSubscription = null;
  }

  Future<void> _connectToDevice(BluetoothDevice device) async {
    try {
      // Check if the device is already connected
      if (_connectedDevice != null && _connectedDevice == device) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Already connected to ${device.name}')),
        );
        return;
      }

      // Attempt to connect to the device
      print('Attempting to connect to ${device.name}');
      await device.connect(timeout: Duration(seconds: 10));

      // Discover services after connecting
      List<BluetoothService> services = await device.discoverServices();
      services.forEach((service) {
        print('Service: ${service.uuid}');
      });

      // Update the state with the connected device
      setState(() {
        _connectedDevice = device;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Connected to ${device.name}')),
      );
    } catch (e) {
      // Handle connection errors
      print('Error connecting to device: $e'); // Log error for debugging
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error connecting to device: $e')),
      );
    }
  }

  Future<void> _disconnectFromDevice() async {
    try {
      if (_connectedDevice != null) {
        print('Disconnecting from ${_connectedDevice!.name}');
        await _connectedDevice!.disconnect();
        setState(() {
          _connectedDevice = null; // Clear the connected device
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Disconnected from device')),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No device connected')),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error disconnecting from device: $e')),
      );
    }
  }

  void _filterResults() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredResults = _scanResults.where((result) {
        final deviceAddress = result.device.id.toString().toLowerCase();
        return deviceAddress.contains(query);
      }).toList();
    });
  }

  @override
  void dispose() {
    _stopScan();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        padding: const EdgeInsets.all(16.0),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.blueAccent, Colors.lightBlueAccent],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(height: 80),
            TextField(
              controller: _searchController,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText: 'Search',
                prefixIcon: Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
              ),
              onChanged: (_) => _filterResults(),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () {
                if (_scanSubscription == null) {
                  _startScan();
                } else {
                  _stopScan();
                }
              },
              style: ElevatedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                textStyle: const TextStyle(fontSize: 18),
                backgroundColor: Colors.white,
                foregroundColor: Colors.blueAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30.0),
                ),
                elevation: 5,
              ),
              child: Text(
                  _scanSubscription == null ? 'Scan for Devices' : 'Stop Scan'),
            ),
            const SizedBox(height: 20),
            if (_connectedDevice != null) ...[
              Text(
                'Connected Device: ${_connectedDevice!.name.isEmpty ? 'Unknown Device' : _connectedDevice!.name}',
                style: const TextStyle(fontSize: 18, color: Colors.white),
              ),
              Text(
                'MAC Address: ${_connectedDevice!.id}',
                style: const TextStyle(fontSize: 14, color: Colors.white),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _disconnectFromDevice,
                style: ElevatedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  textStyle: const TextStyle(fontSize: 18),
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.blueAccent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30.0),
                  ),
                  elevation: 5,
                ),
                child: const Text('Disconnect'),
              ),
              const SizedBox(height: 20),
            ],
            Expanded(
              child: _filteredResults.isEmpty
                  ? const Center(
                      child: Text(
                        'No devices found',
                        style: TextStyle(color: Colors.white, fontSize: 18),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _filteredResults.length,
                      itemBuilder: (context, index) {
                        final device = _filteredResults[index].device;
                        return Card(
                          color: Colors.grey.shade200,
                          elevation: 4,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15.0),
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 10,
                            ),
                            title: Text(
                              device.name.isEmpty
                                  ? 'Unknown Device'
                                  : device.name,
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ElevatedButton(
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => ChatScreen(
                                            deviceName: device.name.isEmpty
                                                ? 'Unknown Device'
                                                : device.name),
                                      ),
                                    );
                                  },
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        "Connect",
                                        style: TextStyle(
                                            color: Colors.black,
                                            fontSize: 16.0),
                                      ),
                                    ],
                                  ),
                                ),

                                // const SizedBox(width: 10),
                                // ElevatedButton(
                                //   onPressed: () async {
                                //     var imagePath =
                                //         "assets/images/flutterblue.png";
                                //     final ByteData data =
                                //         await rootBundle.load(imagePath);
                                //     final Uint8List byteImg =
                                //         data.buffer.asUint8List();
                                //     final image = Imag.decodeImage(byteImg);

                                //     if (_connectedDevice != null) {
                                //       var services = await _connectedDevice!
                                //           .services.first;
                                //       for (var service in services) {
                                //         for (var characteristic
                                //             in service.characteristics) {
                                //           if (characteristic.properties.write) {
                                //             await characteristic.write(byteImg);
                                //           }
                                //         }
                                //       }
                                //     }
                                //   },
                                //   child: const Column(
                                //     children: [
                                //       Icon(Icons.edit, color: Colors.red),
                                //       Text("Edit")
                                //     ],
                                //   ),
                                // ),
                              ],
                            ),
                            subtitle: Text(
                              device.id.toString(),
                              style: const TextStyle(fontSize: 14),
                            ),
                            onTap: () {
                              _connectToDevice(device);
                            },
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
