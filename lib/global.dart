import 'package:flutter/material.dart';

final GlobalKey<NavigatorState> navigatorKey =
    GlobalKey<NavigatorState>();

int viviendaIdActual = 0;
String usuarioActual = "";

// SERVIDOR PRINCIPAL CASA
String servidorBackend =
    //"http://192.168.1.23:8000";
    "http://192.168.1.12:8000";

// STREAM CAMARA CASA
String servidorCamara =
    //"http://192.168.1.23:5001";
    "http://192.168.1.12:5001";

// SERVIDOR PRINCIPAL HOTSPOD
//String servidorBackend =
  //  "http://10.152.254.221:8000";

// STREAM CAMARA HOTSPOD
//String servidorCamara =
  //  "http://10.152.254.221:5001";


// SERVIDOR RED CAMPUS
//String servidorBackend =
  //  "http://172.29.29.228:8000";

// STREAM CAMARA RED CAMPUS
//String servidorCamara =
  //  "http://172.29.29.228:5001";