import SwiftUI

struct CountrySelectorView: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selectedCountry: Country
    @State private var searchText = ""
    
    var filteredCountries: [Country] {
        if searchText.isEmpty {
            return CountryList.all
        } else {
            return CountryList.all.filter { $0.contains(searchText) }
        }
    }
    
    var suggestedCountries: [Country] {
        if searchText.isEmpty {
            return CountryList.suggested
        } else {
            return CountryList.suggested.filter { $0.contains(searchText) }
        }
    }
    
    var body: some View {
        NavigationView {
            ZStack {
                Color.black.edgesIgnoringSafeArea(.all)
                
                VStack(spacing: 0) {
                    // Search bar
                    HStack {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(.gray)
                        
                        TextField("Search", text: $searchText)
                            .foregroundColor(.white)
                    }
                    .padding()
                    .background(Color(UIColor.darkGray).opacity(0.3))
                    .cornerRadius(10)
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 16)
                    
                    // Country list
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 0) {
                            // Suggested section
                            if !suggestedCountries.isEmpty {
                                Text("SUGGESTED")
                                    .font(.caption)
                                    .foregroundColor(.gray)
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 8)
                                
                                ForEach(suggestedCountries) { country in
                                    CountryRow(country: country, isSelected: country.id == selectedCountry.id) {
                                        selectedCountry = country
                                        dismiss()
                                    }
                                }
                                
                                Divider()
                                    .background(Color.gray.opacity(0.5))
                                    .padding(.vertical, 8)
                            }
                            
                            // Alphabetical sections
                            if searchText.isEmpty {
                                let countriesByLetter = CountryList.getCountriesByFirstLetter()
                                let sectionTitles = CountryList.getSectionTitles()
                                
                                ForEach(sectionTitles, id: \.self) { letter in
                                    if let countriesForLetter = countriesByLetter[Character(letter)] {
                                        Text(letter)
                                            .font(.caption)
                                            .foregroundColor(.gray)
                                            .padding(.horizontal, 16)
                                            .padding(.vertical, 8)
                                        
                                        ForEach(countriesForLetter) { country in
                                            CountryRow(country: country, isSelected: country.id == selectedCountry.id) {
                                                selectedCountry = country
                                                dismiss()
                                            }
                                        }
                                    }
                                }
                            } else {
                                // Display search results
                                ForEach(filteredCountries) { country in
                                    CountryRow(country: country, isSelected: country.id == selectedCountry.id) {
                                        selectedCountry = country
                                        dismiss()
                                    }
                                }
                            }
                            
                            // Add extra padding at the bottom for better scrolling
                            Color.clear.frame(height: 40)
                        }
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Select Country")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(.white)
                }
                
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: {
                        dismiss()
                    }) {
                        Image(systemName: "xmark")
                            .font(.title3)
                            .foregroundColor(.white)
                    }
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .preferredColorScheme(.dark)
    }
}

struct CountryRow: View {
    let country: Country
    let isSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            HStack {
                Text(country.flag)
                    .font(.title2)
                
                Text(country.displayText)
                    .foregroundColor(.white)
                
                Spacer()
                
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.white)
                }
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .background(isSelected ? Color(UIColor.darkGray).opacity(0.3) : Color.clear)
        }
        .buttonStyle(PlainButtonStyle())
    }
}

struct CountrySelectorView_Previews: PreviewProvider {
    static var previews: some View {
        CountrySelectorView(selectedCountry: .constant(CountryList.suggested[0]))
            .preferredColorScheme(.dark)
    }
} 