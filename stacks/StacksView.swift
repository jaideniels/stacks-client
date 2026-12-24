//
//  ContentView.swift
//  stacks
//
//  Created by jaydan on 12/9/21.
//

import SwiftUI

struct StacksView: View {
    @EnvironmentObject var model: Model
    @State var showingAuthSheet : Bool
    @State var editMode : Bool
    @State var dataLoaded = false
    @State var showingCreateStackSheet = false
    @State var newStackName = ""
     
    init() {
        UITableView.appearance().backgroundColor = .white
        showingAuthSheet = false
        editMode = false
    }
    
    var body: some View {
        NavigationView {
            VStack {
                Spacer()
                ZStack {
                    HStack {
                        Spacer()
                        Button(editMode ? "Edit" : "Play", action: {
                            editMode.toggle()
                        })
                        Spacer()
                    }
                    
                    HStack {
                        Spacer()
                        if editMode {
                            Button(action: {
                                showingCreateStackSheet = true
                            }) {
                                Image(systemName: "plus")
                            }
                            .padding(.trailing, 20)
                        }
                    }
                }
                List(model.stacks) { stack in
                    if (!stack.isTempStack()) {
                        if editMode {
                            NavigationLink(destination: StackView(stack: stack)) {
                                Text("\(stack.name)")
                            }
                        }
                        else {
                            NavigationLink(destination: GameView(stack: stack)) {
                                HStack {
                                    Text("\(stack.name)")
                                    Spacer()
                                    ProgressRing(progress: model.progress(stack: stack))
                                        .padding(.trailing, 8)
                                }
                            }
                        }
                    }
                }
                .background(Color.white)
                .onAppear() {
                    if !dataLoaded {
                        tryLogin()
                    }
                }
                .sheet(isPresented: $showingAuthSheet, onDismiss: nil) {
                    Spacer()

                    TextField("Token", text:$model.token)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                        .textFieldStyle(.roundedBorder)
                        .multilineTextAlignment(.center)

                    Spacer()
                    
                    Button("Login", action: {
                        showingAuthSheet.toggle()

                        StacksService.setToken(token: model.token)
                        
                        tryLogin()
                    })
                }
                .sheet(isPresented: $showingCreateStackSheet, onDismiss: nil) {
                    VStack {
                        Text("Create New Stack")
                            .font(.headline)
                            .padding()
                        
                        TextField("Stack Name", text: $newStackName)
                            .textFieldStyle(.roundedBorder)
                            .padding()
                        
                        HStack {
                            Button("Cancel") {
                                showingCreateStackSheet = false
                                newStackName = ""
                            }
                            .padding()
                            
                            Button("Create") {
                                let newStack = Stack(id: 0, cards: [], name: newStackName)
                                StacksService.createStack(stack: newStack) { (stack) in
                                    if let bangStack = stack {
                                        model.stacks.append(bangStack)
                                        showingCreateStackSheet = false
                                        newStackName = ""
                                    }
                                }
                            }
                            .disabled(newStackName.isEmpty)
                            .padding()
                        }
                        
                        Spacer()
                    }
                    .padding()
                }
            }
        }
    }

    func tryLogin() {
        StacksService.loadData() { (stacks) in
            if let bangStacks = stacks {
                model.stacks = bangStacks
                dataLoaded = true
                
                StacksService.getScores() { (scores) in
                    if let bangScores = scores {
                        for score in bangScores {
                            model.updateScore(score: score)
                        }
                    }
                }
            }
            else
            {
                showingAuthSheet.toggle()
            }
        }
        
    }
}

// Small ring that fills as a stack is learned: full means every clue is at MAX_SCORE.
struct ProgressRing: View {
    var progress: Double
    var size: CGFloat = 22
    var lineWidth: CGFloat = 4

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.gray.opacity(0.2), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(progress >= 1 ? Color.green : Color.accentColor,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut, value: progress)
        }
        .frame(width: size, height: size)
        .accessibilityElement()
        .accessibilityLabel("\(Int((progress * 100).rounded())) percent learned")
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        StacksView()
            .environmentObject({ () -> Model in
                let envObj = Model()
                return envObj
            }() )
    }
}
