
import SwiftUI
import AppTrackingTransparency
import AdSupport

struct OnboardingView: View {
    @State private var selection = 0
      var body: some View {
          NavigationView {
              ZStack {
                  if UIScreen.main.bounds.width == 375 {
                      Image("onboard1")
                          .resizable()
                          .scaledToFill()
                          .offset(y: -50)
                          .ignoresSafeArea()
                  } else {
                      Image("onboard1")
                          .resizable()
                          .scaledToFill()
                          .ignoresSafeArea()
                  }
                  VStack(spacing: 5 * sizeScreen()) {
                      Spacer()
                            VStack(spacing: 20 * sizeScreen()) {
                                Spacer()
                                NavigationLink(destination: Onboarding2View().navigationBarBackButtonHidden()) {
                                    RoundedRectangle(cornerRadius: 100 * sizeScreen())
                                        .frame(width: 349 * sizeScreen(), height: 52 * sizeScreen())
                                        .foregroundStyle(.blueOne)
                                        .overlay(
                                            Text("Get Started")
                                                .multilineTextAlignment(.center)
                                                .foregroundStyle(.white)
                                                .font(.custom("Poppins-SemiBold", size: 16 * sizeScreen()))
                                        )
                                }
                                
                            }
                                .padding(.vertical, UIScreen.main.bounds.width == 375 ? 35 * sizeScreen() : 20 * sizeScreen())
                  }
                  .padding(.bottom, UIScreen.main.bounds.width == 375 ? 120 * sizeScreen() : 40 * sizeScreen())
              }
              
          }
          .onAppear{
              DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                  if ATTrackingManager.trackingAuthorizationStatus == .notDetermined {
                      ATTrackingManager.requestTrackingAuthorization { status in
                          print("Tracking status: \(status)")
                      }
                  }
              }
          }

         
          
      }
  }
func requestTrackingIfNeeded() {
    if #available(iOS 14, *) {
        if ATTrackingManager.trackingAuthorizationStatus == .notDetermined {
            ATTrackingManager.requestTrackingAuthorization { status in
                print("Tracking status: \(status.rawValue)")
            }
        } else {
            print("Tracking already requested: \(ATTrackingManager.trackingAuthorizationStatus.rawValue)")
        }
    }
}
