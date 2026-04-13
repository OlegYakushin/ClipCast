

import SwiftUI

struct Onboarding4View: View {
    @State private var selection = 0
    @AppStorage("hasSeenOnboarding") var hasSeenOnboarding: Bool = false
      var body: some View {
              ZStack {
                  if UIScreen.main.bounds.width == 375 {
                      Image("onboard4")
                          .resizable()
                          .scaledToFill()
                          .offset(y: -50)
                          .ignoresSafeArea()
                  } else {
                      Image("onboard4")
                          .resizable()
                          .scaledToFill()
                          .ignoresSafeArea()
                  }
                  VStack(spacing: 10 * sizeScreen()) {
                      Spacer()
                      Image("overlayImage")
                          .resizable()
                          .frame(width: 343 * sizeScreen(), height: 252 * sizeScreen())
                          .overlay(
                            VStack(spacing: 20 * sizeScreen()) {
                             Spacer()
                                    RoundedRectangle(cornerRadius: 100 * sizeScreen())
                                        .frame(width: 349 * sizeScreen(), height: 52 * sizeScreen())
                                        .foregroundStyle(.blueOne)
                                        .overlay(
                                            Text("Continue")
                                                .multilineTextAlignment(.center)
                                                .foregroundStyle(.white)
                                                .font(.custom("Poppins-SemiBold", size: 16 * sizeScreen()))
                                        )
                                        .onTapGesture{
                                            hasSeenOnboarding = true
                                }
                                
                            }
                                .padding(.vertical, UIScreen.main.bounds.width == 375 ? 35 * sizeScreen() : 15 * sizeScreen())
                      )
                  
                  }
                  .padding(.bottom, UIScreen.main.bounds.width == 375 ? 120 * sizeScreen() : 40 * sizeScreen())
              }
          
      }
  }
