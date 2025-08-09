import Foundation

struct Country: Identifiable, Hashable {
    let id = UUID()
    let name: String
    let code: String
    let flag: String
    let dialCode: String
    
    var displayText: String {
        return "\(name) (\(dialCode))"
    }
    
    func contains(_ query: String) -> Bool {
        let lowercasedQuery = query.lowercased()
        return name.lowercased().contains(lowercasedQuery) ||
               code.lowercased().contains(lowercasedQuery) ||
               dialCode.lowercased().contains(lowercasedQuery)
    }
}

class CountryList {
    static let suggested: [Country] = [
        Country(name: "Spain", code: "ES", flag: "🇪🇸", dialCode: "+34"),
        Country(name: "Japan", code: "JP", flag: "🇯🇵", dialCode: "+81"),
        Country(name: "United States", code: "US", flag: "🇺🇸", dialCode: "+1"),
        Country(name: "France", code: "FR", flag: "🇫🇷", dialCode: "+33"),
        Country(name: "Germany", code: "DE", flag: "🇩🇪", dialCode: "+49"),
        Country(name: "Italy", code: "IT", flag: "🇮🇹", dialCode: "+39"),
        Country(name: "United Kingdom", code: "GB", flag: "🇬🇧", dialCode: "+44"),
        Country(name: "Poland", code: "PL", flag: "🇵🇱", dialCode: "+48")
    ]
    
    static let all: [Country] = [
        // A
        Country(name: "Afghanistan", code: "AF", flag: "🇦🇫", dialCode: "+93"),
        Country(name: "Åland Islands", code: "AX", flag: "🇦🇽", dialCode: "+358"),
        Country(name: "Albania", code: "AL", flag: "🇦🇱", dialCode: "+355"),
        Country(name: "Algeria", code: "DZ", flag: "🇩🇿", dialCode: "+213"),
        Country(name: "American Samoa", code: "AS", flag: "🇦🇸", dialCode: "+1"),
        Country(name: "Andorra", code: "AD", flag: "🇦🇩", dialCode: "+376"),
        Country(name: "Angola", code: "AO", flag: "🇦🇴", dialCode: "+244"),
        Country(name: "Anguilla", code: "AI", flag: "🇦🇮", dialCode: "+1"),
        Country(name: "Antarctica", code: "AQ", flag: "🇦🇶", dialCode: "+672"),
        Country(name: "Antigua and Barbuda", code: "AG", flag: "🇦🇬", dialCode: "+1"),
        Country(name: "Argentina", code: "AR", flag: "🇦🇷", dialCode: "+54"),
        Country(name: "Armenia", code: "AM", flag: "🇦🇲", dialCode: "+374"),
        Country(name: "Aruba", code: "AW", flag: "🇦🇼", dialCode: "+297"),
        Country(name: "Australia", code: "AU", flag: "🇦🇺", dialCode: "+61"),
        Country(name: "Austria", code: "AT", flag: "🇦🇹", dialCode: "+43"),
        Country(name: "Azerbaijan", code: "AZ", flag: "🇦🇿", dialCode: "+994"),
        
        // B
        Country(name: "Bahamas", code: "BS", flag: "🇧🇸", dialCode: "+1"),
        Country(name: "Bahrain", code: "BH", flag: "🇧🇭", dialCode: "+973"),
        Country(name: "Bangladesh", code: "BD", flag: "🇧🇩", dialCode: "+880"),
        Country(name: "Barbados", code: "BB", flag: "🇧🇧", dialCode: "+1"),
        Country(name: "Belarus", code: "BY", flag: "🇧🇾", dialCode: "+375"),
        Country(name: "Belgium", code: "BE", flag: "🇧🇪", dialCode: "+32"),
        Country(name: "Belize", code: "BZ", flag: "🇧🇿", dialCode: "+501"),
        Country(name: "Benin", code: "BJ", flag: "🇧🇯", dialCode: "+229"),
        Country(name: "Bermuda", code: "BM", flag: "🇧🇲", dialCode: "+1"),
        Country(name: "Bhutan", code: "BT", flag: "🇧🇹", dialCode: "+975"),
        Country(name: "Bolivia", code: "BO", flag: "🇧🇴", dialCode: "+591"),
        Country(name: "Bosnia and Herzegovina", code: "BA", flag: "🇧🇦", dialCode: "+387"),
        Country(name: "Botswana", code: "BW", flag: "🇧🇼", dialCode: "+267"),
        Country(name: "Brazil", code: "BR", flag: "🇧🇷", dialCode: "+55"),
        Country(name: "British Indian Ocean Territory", code: "IO", flag: "🇮🇴", dialCode: "+246"),
        Country(name: "British Virgin Islands", code: "VG", flag: "🇻🇬", dialCode: "+1"),
        Country(name: "Brunei", code: "BN", flag: "🇧🇳", dialCode: "+673"),
        Country(name: "Bulgaria", code: "BG", flag: "🇧🇬", dialCode: "+359"),
        Country(name: "Burkina Faso", code: "BF", flag: "🇧🇫", dialCode: "+226"),
        Country(name: "Burundi", code: "BI", flag: "🇧🇮", dialCode: "+257"),
        
        // C
        Country(name: "Cambodia", code: "KH", flag: "🇰🇭", dialCode: "+855"),
        Country(name: "Cameroon", code: "CM", flag: "🇨🇲", dialCode: "+237"),
        Country(name: "Canada", code: "CA", flag: "🇨🇦", dialCode: "+1"),
        Country(name: "Cape Verde", code: "CV", flag: "🇨🇻", dialCode: "+238"),
        Country(name: "Cayman Islands", code: "KY", flag: "🇰🇾", dialCode: "+1"),
        Country(name: "Central African Republic", code: "CF", flag: "🇨🇫", dialCode: "+236"),
        Country(name: "Chad", code: "TD", flag: "🇹🇩", dialCode: "+235"),
        Country(name: "Chile", code: "CL", flag: "🇨🇱", dialCode: "+56"),
        Country(name: "China", code: "CN", flag: "🇨🇳", dialCode: "+86"),
        Country(name: "Christmas Island", code: "CX", flag: "🇨🇽", dialCode: "+61"),
        Country(name: "Cocos Islands", code: "CC", flag: "🇨🇨", dialCode: "+61"),
        Country(name: "Colombia", code: "CO", flag: "🇨🇴", dialCode: "+57"),
        Country(name: "Comoros", code: "KM", flag: "🇰🇲", dialCode: "+269"),
        Country(name: "Cook Islands", code: "CK", flag: "🇨🇰", dialCode: "+682"),
        Country(name: "Costa Rica", code: "CR", flag: "🇨🇷", dialCode: "+506"),
        Country(name: "Croatia", code: "HR", flag: "🇭🇷", dialCode: "+385"),
        Country(name: "Cuba", code: "CU", flag: "🇨🇺", dialCode: "+53"),
        Country(name: "Curaçao", code: "CW", flag: "🇨🇼", dialCode: "+599"),
        Country(name: "Cyprus", code: "CY", flag: "🇨🇾", dialCode: "+357"),
        Country(name: "Czech Republic", code: "CZ", flag: "🇨🇿", dialCode: "+420"),
        
        // Add more countries as needed
        // For brevity, I'm only including a subset
        
        // Suggested countries are also included in the full list
        Country(name: "Spain", code: "ES", flag: "🇪🇸", dialCode: "+34"),
        Country(name: "Japan", code: "JP", flag: "🇯🇵", dialCode: "+81"),
        Country(name: "United States", code: "US", flag: "🇺🇸", dialCode: "+1"),
        Country(name: "France", code: "FR", flag: "🇫🇷", dialCode: "+33"),
        Country(name: "Germany", code: "DE", flag: "🇩🇪", dialCode: "+49"),
        Country(name: "Italy", code: "IT", flag: "🇮🇹", dialCode: "+39"),
        Country(name: "United Kingdom", code: "GB", flag: "🇬🇧", dialCode: "+44"),
        Country(name: "Poland", code: "PL", flag: "🇵🇱", dialCode: "+48")
    ]
    
    static func getCountriesByFirstLetter() -> [Character: [Country]] {
        let sortedCountries = all.sorted { $0.name < $1.name }
        var countriesByLetter: [Character: [Country]] = [:]
        
        for country in sortedCountries {
            if let firstChar = country.name.first {
                if countriesByLetter[firstChar] == nil {
                    countriesByLetter[firstChar] = []
                }
                countriesByLetter[firstChar]?.append(country)
            }
        }
        
        return countriesByLetter
    }
    
    static func getSectionTitles() -> [String] {
        let countriesByLetter = getCountriesByFirstLetter()
        return countriesByLetter.keys.map { String($0) }.sorted()
    }
} 