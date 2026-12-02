//
//  ARTagSceneView.swift
//  AeroEye
//
//  Bridges the controller-owned ARSCNView into SwiftUI.
//

import ARKit
import SwiftUI

struct ARTagSceneView: UIViewRepresentable {
    let controller: ARTagSessionController

    func makeUIView(context: Context) -> ARSCNView {
        controller.sceneView
    }

    func updateUIView(_ uiView: ARSCNView, context: Context) {
        // The AR session and scene graph are managed by ARTagSessionController.
    }
}
