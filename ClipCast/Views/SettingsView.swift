//
//  SettingsView.swift
//  ClipCast
//
//  Created by Oleg Yakushin on 26/8/25.
//

import SwiftUI

struct SettingsView: View {
    @State private var showShareSheet = false
    @Environment(\.presentationMode) var presentationMode
    var body: some View {
        ZStack {
            if UIScreen.main.bounds.width == 375 {
                Image("backgroundImage")
                    .resizable()
                    .ignoresSafeArea()
            } else {
                Image("backgroundImage")
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
            }
 
                VStack {
                    HStack {
                        Image("backButton")
                            .resizable()
                            .frame(width: 24 * sizeScreen(), height: 24 * sizeScreen())
                            .onTapGesture {
                                presentationMode.wrappedValue.dismiss()
                            }
                        Spacer()
                        Text("Settings")
                            .foregroundStyle(.white)
                            .font(.custom("Poppins-Light", size: 24 * sizeScreen()))
                        Spacer()
                        Image("backButton")
                            .resizable()
                            .frame(width: 24 * sizeScreen(), height: 24 * sizeScreen())
                            .opacity(0)
                    }
                    .padding()
                    ScrollView(showsIndicators: false) {
                    Button(action: {
                        showShareSheet = true
                    }) {
                        Image("shareImage")
                            .resizable()
                            .frame(width: 360 * sizeScreen(), height: 88 * sizeScreen())
                    }
                    Button(action: {
                        if let url = URL(string: "https://apps.apple.com/app/id6749899260?action=write-review") {
                            UIApplication.shared.open(url)
                        }
                    }) {
                        Image("rateImage")
                            .resizable()
                            .frame(width: 360 * sizeScreen(), height: 88 * sizeScreen())
                    }
                        Link(destination: URL(string: "https://sites.google.com/view/screen-rec-cast-terms/home")!) {
                            Image("termsImage")
                                .resizable()
                                .frame(width: 360 * sizeScreen(), height: 88 * sizeScreen())
                        }
                        Link(destination: URL(string: "https://sites.google.com/view/screen-rec-cast-privacy-policy/home")!) {
                            Image("privacyImage")
                                .resizable()
                                .frame(width: 360 * sizeScreen(), height: 88 * sizeScreen())
                                .padding(.bottom, 90 * sizeScreen())
                        }
                }
                 
            }
            .padding(.top, UIScreen.main.bounds.width == 375 ? 5 * sizeScreen() : 40 * sizeScreen())
        }
        .sheet(isPresented: $showShareSheet) {
            ActivityView(activityItems: ["Check out this cool app! https://apps.apple.com/app/id6749899260"]).presentationDetents([.medium])
               }
    }
}
