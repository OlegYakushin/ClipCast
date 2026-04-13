

import SwiftUI
import StoreKit

struct Onboarding3View: View {
    @State private var selection = 0
    
    var body: some View {
        ZStack {
            if UIScreen.main.bounds.width == 375 {
                Image("onboard3")
                    .resizable()
                    .scaledToFill()
                    .offset(y: -50)
                    .ignoresSafeArea()
            } else {
                Image("onboard3")
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
            }
            VStack(spacing: 10 * sizeScreen()) {
                Spacer()
                        VStack(spacing: 20 * sizeScreen()) {
                            Spacer()
                            NavigationLink(destination: Onboarding4View().navigationBarBackButtonHidden()) {
                                RoundedRectangle(cornerRadius: 100 * sizeScreen())
                                    .frame(width: 349 * sizeScreen(), height: 52 * sizeScreen())
                                    .foregroundStyle(.blueOne)
                                    .overlay(
                                        Text("Continue")
                                            .multilineTextAlignment(.center)
                                            .foregroundStyle(.white)
                                            .font(.custom("Poppins-SemiBold", size: 16 * sizeScreen()))
                                    )
                            }
                            
                        }
                        .padding(.vertical, UIScreen.main.bounds.width == 375 ? 35 * sizeScreen() : 15 * sizeScreen())
           
            }
            .padding(.bottom, UIScreen.main.bounds.width == 375 ? 120 * sizeScreen() : 40 * sizeScreen())
        }
        .onAppear {
            SKStoreReviewController.requestReview()
        }
    }
}
